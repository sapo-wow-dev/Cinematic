-- The replay bench's coverage of the game's own UI work (Lua 5.1, or
-- Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/simcoverage.lua
-- 2026-12-02, "Simulator: bench first" (Tools/sim/coverage.md). Holds:
--  - the frame scripts the game runs itself (Tools/sim/blizzard/scripts.lua):
--    OnShow and OnHide as frames come into view and go, through the parents,
--    IsVisible through them, and the probe /cine debug simhere runs in the
--    game (ns.SimScriptsProbe) answered as the bench's stand-in expects
--    (EXPECTED below; the game's own answer, once logged, goes in GAME and
--    must match);
--  - a hook Cinematic sets on a game frame's OnShow running when the
--    recording has the game show it, as an entry job of its own;
--  - the recorder writing every game function Cinematic hooks
--    (Core.HOOKED_FUNCTIONS: each global hooked on the bench listed there,
--    but the ones left out on purpose), and the frames and methods added for
--    the gaps (Core.EXTRA_ROOTS, SetUnit);
--  - a key the test presses for you (Core.asPlayer) written as the game's
--    call, Cinematic's own left out;
--  - Tools/sim/coverage.lua's report: every hook set, the game's tooltip
--    OnShow among those that ran.
-- luacheck: push ignore 111 112 113 211 212 213
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- What the stand-in answers to the probe (P > C > G, P hidden at the start).
local EXPECTED = "C:Hide under hidden P=; C:Show under hidden P=; P:Show=G+ C+ P+; P:Show again=; C:Hide=G- C-; "
	.. "C:SetShown(true)=G+ C+; P:Hide=G- C- P-; P:SetShown(true)=G+ C+ P+; C:IsVisible=true; P:Hide, C:IsVisible=G- C- P- false"
-- The game's answer (the "simhere scripts|" line of /cine debug simhere): run
-- q9fd9, Forever 1.60.1 (71139), 2026-12-02. Children first, the frame last.
-- Retail 12.1.7 (71263) answered the same (qc00e, 2026-12-03).
local GAME = "C:Hide under hidden P=; C:Show under hidden P=; P:Show=G+ C+ P+; P:Show again=; C:Hide=G- C-; "
	.. "C:SetShown(true)=G+ C+; P:Hide=G- C- P-; P:SetShown(true)=G+ C+ P+; C:IsVisible=true; P:Hide, C:IsVisible=G- C- P- false"

local Bench = dofile("Tools/sim/bench.lua")
local Synthetic = dofile("Tools/sim/synthetic.lua")

-- The probe, on the dev copy (it holds Dev/SimCalibrateTest.lua).
do
	local bench = Bench.New({ client = "forever", toc = "CinematicDev.toc" })
	local probe = bench.ns.SimScriptsProbe
	Check("the dev copy's probe loads on the bench (ns.SimScriptsProbe)", type(probe) == "function")
	if type(probe) == "function" then
		local ok, line = pcall(probe)
		Check("OnShow/OnHide/IsVisible on the bench as the stand-in expects", ok and line == EXPECTED,
			ok and line or tostring(line))
		if GAME then
			Check("the bench's answer is the game's (simhere scripts)", line == GAME, GAME)
		else
			print("SKIP the game's answer not logged yet (GAME: /cine debug simhere's \"simhere scripts|\" line)")
		end
	end
	-- Cinematic's own frame: a script it set runs as the frame comes into view.
	local M = bench.wow.Methods
	local f = CreateFrame("Frame", nil, UIParent)
	local ran = 0
	f:Hide()
	f:SetScript("OnShow", function() ran = ran + 1 end)
	f:Show()
	f:Show()
	Check("OnShow once as a hidden frame shows, not again while shown", ran == 1, ran)
	local hooked = 0
	f:HookScript("OnHide", function() hooked = hooked + 1 end)
	UIParent:Hide()
	UIParent:Show()
	Check("a hooked OnHide runs as its parent hides", hooked == 1, hooked)
	Check("IsVisible through the parents", (function()
		local p = CreateFrame("Frame", nil, UIParent)
		local c = CreateFrame("Frame", nil, p)
		p:Hide()
		local hidden = c:IsVisible() == false and c:IsShown() ~= false
		p:Show()
		return hidden and c:IsVisible() == true
	end)())
	-- The hook sites noted, with where they were set.
	local sites, withFile = 0, 0
	for _, rec in ipairs(bench.hookSites or {}) do
		sites = sites + 1
		if tostring(rec.site):find("%.lua:%d+$") then withFile = withFile + 1 end
	end
	Check("every hook Cinematic sets noted with its file and line", sites > 50 and withFile == sites,
		("%d of %d"):format(withFile, sites))

	-- Recorder: every game function Cinematic hooks is written, but the ones
	-- left out on purpose (the bench writes settings itself; a reload or the
	-- test helpers aren't play; CreateFrame is Cinematic's own frames).
	local LEFT_OUT = { SetCVar = true, ConsoleExec = true, ReloadUI = true, ResetTestCvars = true, CreateFrame = true }
	local text = io.open("Tools/sim/recorder/SimCore.lua"):read("*a")
	local list = text:match("Core%.HOOKED_FUNCTIONS = (%b{})") or ""
	local recorded = {}
	for name in list:gmatch('"([%w_]+)"') do recorded[name] = true end
	local missing = {}
	for _, rec in ipairs(bench.hookSites or {}) do
		if rec.target == _G and not recorded[rec.name] and not LEFT_OUT[rec.name] then
			missing[#missing + 1] = rec.name .. " (" .. rec.site .. ")"
		end
	end
	table.sort(missing)
	Check("the recorder writes every game function Cinematic hooks (Core.HOOKED_FUNCTIONS)", #missing == 0,
		table.concat(missing, ", "))
	local methods = text:match("Core%.HOOKED_METHODS = (%b{})") or ""
	Check("the tooltip over a unit written (SetUnit among Core.HOOKED_METHODS)", methods:find('"SetUnit"') ~= nil)
	local extra = text:match("Core%.EXTRA_ROOTS = (%b{})") or ""
	local want = { "TargetFrame.spellbar", "PlayerCastingBarFrame", "ExtraActionBarFrame", "GameTooltip" }
	local lacking = {}
	for _, path in ipairs(want) do
		if not extra:find('"' .. path:gsub("%.", "%%.") .. '"') then lacking[#lacking + 1] = path end
	end
	Check("the cast bars, extra action button and tooltip mapped (Core.EXTRA_ROOTS)", #lacking == 0,
		table.concat(lacking, ", "))
end

-- A hook on a game frame's OnShow runs when the recording has the game show
-- it: an entry job of its own ("script OnShow <path>").
do
	local bench = Bench.New({ client = "forever" })
	local tip = bench:GameFrame("UIParent, TestTip")
	local runs = 0
	tip:Hide()
	tip:HookScript("OnShow", function() runs = runs + 1 end)
	bench.counting = true
	bench:GameCall("F:UIParent, TestTip:Show")
	bench.counting = false
	Check("a game frame's OnShow hook runs on the game's recorded Show", runs == 1, runs)
	local job = bench.jobs["script OnShow UIParent, TestTip"]
	Check("as an entry job of its own", job and job.runs == 1 and job.entry ~= false, job and job.runs)
end

-- The recorder: a key pressed for you is written as the game's; Cinematic's
-- own call left out.
do
	local stack = "Interface/AddOns/CinematicDev/Dev/SimCalibrateTest.lua:400: in function <x>"
	rawset(_G, "debugstack", function() return stack end)
	-- (The frame walk ends as the game's does: the stand-in's catch-all stub
	-- would answer forever.)
	local enumerate = rawget(_G, "EnumerateFrames")
	rawset(_G, "EnumerateFrames", function() return nil end)
	local ns = {}
	local chunk = assert(loadfile("Tools/sim/recorder/SimCore.lua"))
	chunk("CinematicDev", ns)
	local Core = ns.SimCore
	local target = { header = {}, lines = {}, frames = {} }
	local ok, err = pcall(Core.StartStream, target, { calls = true })
	Check("the recorder streams on the stand-in", ok, not ok and err or nil)
	if ok then
		local before = #target.lines
		Core.WriteCall("MoveViewLeftStart", 0.75)
		Check("Cinematic's own call left out", #target.lines == before)
		Core.asPlayer = true
		Core.WriteCall("MoveViewLeftStart", 0.75)
		Core.asPlayer = false
		local last = target.lines[#target.lines] or ""
		Check("a key pressed for you (Core.asPlayer) written as the game's", #target.lines == before + 1
			and last:find("\th\tMoveViewLeftStart", 1, true) ~= nil, last)
		Core.StopStream()
		-- (A key the frame hasn't: nil. Not an unknown global: the stand-in's
		-- answer to one is its catch-all stub, the game's nil.)
		Check("Core.Resolve: a path through a global's keys", Core.Resolve("UIParent") == UIParent
			and Core.Resolve("UIParent.nosuchkey") == nil,
			("%s, %s"):format(tostring(Core.Resolve("UIParent")), tostring(Core.Resolve("UIParent.nosuchkey"))))
	end
	rawset(_G, "debugstack", nil)
	rawset(_G, "EnumerateFrames", enumerate)
end

-- The coverage report runs and finds a hook that ran.
do
	local pipe = io.popen((os.getenv("CINE_LUA") or "lua5.1") .. " Tools/sim/coverage.lua --synthetic-check 2>&1")
	local out = pipe and pipe:read("*a") or ""
	if pipe then pipe:close() end
	Check("Tools/sim/coverage.lua reports hooks (on a synthetic city)", out:find("hooks ran in some scenario", 1, true)
		~= nil and out:find("\nran ", 1, true) ~= nil, out:sub(-300))
end

-- The Stub audit (Tools/sim/coverage.lua --stubs; 2026-12-03): every
-- recording played, each answer of the stand-in's catch-all stub (a table, so
-- truthy) listed by name. Each name answered 0.5 a frame or more in any
-- recording (a hot path: every frame, every plate) is either stood in with
-- the game's answer (STOOD_IN: it must not come back) or listed in NOT_KNOWN
-- with why. A new hot one fails until it's one or the other.
local HOT = 0.5
local STOOD_IN = {
	-- (bench.lua, each with where the answer was checked.)
	CinematicRuleEditor = "Cinematic's own globals: none till its code makes them (UI/RuleEditor.lua)",
	UnitInParty = "false out of a group (API docs: a bool), as the bench's IsInGroup",
	UnitInRaid = "nil out of a raid (API docs: an index or nil)",
	UnitTokenFromGUID = "the recording's token for that GUID, else nil (API docs: a token or nil)",
	["frame:GetStatusBarTexture"] = "a game bar's fill texture (engine rule secrets-combat, the clip on it)",
	["frame:IsIgnoringParentAlpha"] = "kept as set, false unset",
}
local NOT_KNOWN = {
	-- (Frames looked up by name (the Follow HUD's and Cinematic layout's lists, 2026-12-13),
	-- that the recordings' frame map lacks: never shown in them, or not on that client. The
	-- game gives the frame or nil; which, per recording, isn't recorded.)
	C_Navigation = "the dev copy's wind guide's marker (Dev/WindGuide.lua), not recorded",
	CastingBarFrame = "a frame the recording lacks", GamepadPlayerCastingBarFrame = "a frame the recording lacks",
	LossOfControlFrame = "a frame the recording lacks", MainMenuBar = "a frame the recording lacks",
	OverrideActionBar = "a frame the recording lacks", SpellActivationOverlayContainerFrame = "a frame the recording lacks",
	SpellActivationOverlayFrame = "a frame the recording lacks", SwingTimerMainHandFrame = "a frame the recording lacks",
	SwingTimerOffHandFrame = "a frame the recording lacks", SwingTimerRangedFrame = "a frame the recording lacks",
	UnitIsAFK = "whether you are away (Camera.lua's scene for it), not recorded",
	-- (Another addon's: nil without it, and none recorded with it.)
	DUIQuestFrame = "DialogueUI's, not recorded", DaylightUIProcs = "DaylightUI's, not recorded",
	FlareUI_ActionBar1 = "FlareUI's, not recorded", FlareUI_ActionBar2 = "FlareUI's, not recorded",
	FlareUI_ActionBar3 = "FlareUI's, not recorded",
	-- (A part the recording's frame map lacks: the old minutes recorded before
	-- the plate template was, or a part this client's template hasn't. The
	-- stub's IsForbidden is truthy: Checks.Reachable leaves the part alone.)
	["frame:AurasFrame"] = "plate part the recording lacks", ["frame:HealthBarsContainer"] = "plate part the recording lacks",
	["frame:Icon"] = "cast bar part the recording lacks", ["frame:RaidTargetFrame"] = "plate part the recording lacks",
	["frame:CastBarsContainer"] = "plate part the recording lacks", ["frame:WidgetContainer"] = "plate part the recording lacks",
	["frame:SoftTargetFrame"] = "plate part the recording lacks", ["frame:PlayerLevelDiffFrame"] = "plate part the recording lacks",
	["frame:LevelFrame"] = "plate part the recording lacks", ["frame:ClassificationFrame"] = "plate part the recording lacks",
	["frame:CastBar"] = "plate part the recording lacks", ["frame:BuffFrame"] = "plate part the recording lacks",
	["frame:BorderShield"] = "cast bar part the recording lacks", ["frame:HealthBarText"] = "unit frame part the recording lacks",
	["frame:ManaBarText"] = "unit frame part the recording lacks",
	["frame:Background"] = "chat window part the recording lacks", ["frame:ScrollBar"] = "chat window part the recording lacks",
	["frame:ScrollToBottomButton"] = "chat window part the recording lacks",
	-- (A method the stand-in's frames lack, its answer read with type() or
	-- kept only: the stub reads as none.)
	["frame:IsShowOnlyName"] = "the bench's no; read as == true (PlateLayout.lua): the game's per plate not recorded",
	["frame:GetSpellID"] = "a Cooldown Manager item's spell: type-checked, the game's not recorded",
	["frame:GetCooldownID"] = "a Cooldown Manager item's id: type-checked, the game's not recorded",
	["frame:GetFontObject"] = "kept only (PlateParts.lua); the game's not recorded",
	["frame:GetShadowOffset"] = "the game's not recorded", ["frame:GetOwner"] = "a tooltip's owner: not recorded",
	["frame:SetTextScale"] = "a setter: nothing read", ["frame:SetShadowOffset"] = "a setter: nothing read",
	["frame:CanChangeHitTestPoints"] = "plate clicks (PlateClicks.lua): the game's per plate answer not recorded; the stub reads as yes",
	["frame:ClearAllHitTestPoints"] = "a setter: nothing read (plate clicks)",
	["frame:SetRotation"] = "a setter: nothing read", ["frame:SetDrawLayer"] = "a setter: nothing read",
	-- (The game's answer per unit, spell or moment, none recorded.)
	GetSpellBaseCooldown = "per spell: type-checked, the game's numbers not recorded",
	UnitThreatSituation = "per unit (retail plates): not recorded", UnitHealthPercent = "secret curve result: not recorded",
	UnitIsPVP = "the bench's no: per unit, not recorded", UnitIsPVPFreeForAll = "the bench's no: per unit, not recorded",
	UnitIsInMyGuild = "the bench's no: per unit, not recorded",
	UnitIsVisible = "the bench's no: engine rule nameplates-units read false on a plate's unit; others not recorded",
	C_RecentAllies = "IsRecentAllyByGUID per player: not recorded (the stub answers yes)",
	C_AddOnProfiler = "asked while profiling only, its answer type-checked: the game's own figure not recorded",
	C_Secrets = "per spell (ShouldSpellCooldownBeSecret): read as == true, the stub reads as no; the game's not recorded",
	GetSheathState = "not recorded", IsKeyDown = "the bench's no: keys not recorded",
	GetCurrentKeyBoardFocus = "Dev/JumpWatch.lua: the focused edit box not recorded",
	C_MountJournal = "GetMountFromSpell per spell: not recorded", C_NamePlate = "GetNamePlateSize: type-checked, not recorded",
	C_NamePlateManager = "hit test insets: not recorded", C_GamePad = "retail: the pad's state not recorded",
	InputUtil = "IsGamepadUIEnabled (ns.PadInUse, each frame since 2026-12-27): read as == true, the stub reads as no; not recorded",
	C_TooltipInfo = "tooltip data (NPC titles, minimap mouseover): not recorded", C_Weather = "not recorded",
	C_PvP = "GetZonePVPInfo: not recorded", C_ChatBubbles = "bubbles not recorded",
	CreateFontFamily = "a font object: not recorded",
	Enum = "retail: no API docs exported for retail (Tools/engine/api), so no Enum",
	-- (The game's windows, closed in every recording: hidden="true" in
	-- Blizzard's XML, the stub's IsShown false.)
	SettingsPanel = "closed: the stub's IsShown false; its category list not recorded",
	SpellBookFrame = "closed, IsShown false", PlayerSpellsFrame = "closed, IsShown false", MacroFrame = "closed, IsShown false",
}
-- The stand-ins themselves, on a bench of their own.
do
	local bench = Bench.New({ client = "forever", stubAudit = true })
	bench.state.units.nameplate3 = { exists = true, guid = "Creature-0-1-2-3-4-5" }
	bench.state.units.target = { exists = true, guid = "Player-1-2" }
	Check("Cinematic's own global not made yet: nil (CinematicRuleEditor)", _G.CinematicRuleEditor == nil
		and _G.CinematicNoSuchFrame == nil)
	Check("UnitInParty false, UnitInRaid nil out of a group", UnitInParty("target") == false and UnitInRaid("target") == nil)
	Check("UnitTokenFromGUID: the recording's token, nil for a GUID none has",
		UnitTokenFromGUID("Creature-0-1-2-3-4-5") == "nameplate3" and UnitTokenFromGUID("Player-1-2") == "target"
		and UnitTokenFromGUID("Creature-9") == nil, tostring(UnitTokenFromGUID("Creature-0-1-2-3-4-5")))
	local bar = CreateFrame("StatusBar", nil, UIParent)
	rawset(bar, "_gamePath", "test bar")
	local fill = bar:GetStatusBarTexture()
	Check("a game bar's fill texture, the same each time", type(fill) == "table" and rawget(fill, "_kind") == "Texture"
		and bar:GetStatusBarTexture() == fill)
	fill:SetVertexColor(0.2, 0.4, 0.6)
	local r, g, b, a = fill:GetVertexColor()
	Check("a region's color read back as set", r == 0.2 and g == 0.4 and b == 0.6 and a == 1)
	Check("ignoring the parent's alpha: false unset, as set after", bar:IsIgnoringParentAlpha() == false and (function()
		bar:SetIgnoreParentAlpha(true)
		return bar:IsIgnoringParentAlpha() == true
	end)())
	-- (The audit's names: a call off a stub's answer, and the bench's no.)
	bench.counting = true
	local _ = C_NoSuchThing.GetIt().field
	UnitIsNoSuchThing("target")
	bench.counting = false
	local counts = bench.stubAudit.counts
	Check("the audit names a chain off the stub and the bench's no", counts["C_NoSuchThing.GetIt()"] == 1
		and counts["C_NoSuchThing.GetIt().field"] == 1 and counts["UnitIsNoSuchThing() -> no"] == 1)
end
do
	local pipe = io.popen((os.getenv("CINE_LUA") or "lua5.1") .. " Tools/sim/coverage.lua --stubs 2>&1")
	local out = pipe and pipe:read("*a") or ""
	if pipe then pipe:close() end
	Check("the Stub audit plays every recording and lists the stub's answers", out:find("names answered by the stub", 1,
		true) ~= nil, out:sub(-300))
	local back, unlisted, notes = {}, {}, {}
	for line in out:gmatch("[^\n]+") do
		local rate, path = line:match("^stub%s+([%d.]+) a frame  (.-)%s+%(")
		rate = tonumber(rate)
		if rate and rate >= HOT then
			local root = path:match("^(frame:[%w_]+)") or path:match("^([%w_]+)") or path
			if STOOD_IN[root] then
				back[#back + 1] = ("%s %.2f"):format(path, rate)
			elseif not STOOD_IN[root] and not NOT_KNOWN[root] then
				unlisted[root] = unlisted[root] or ("%s %.2f"):format(path, rate)
			elseif NOT_KNOWN[root] then
				notes[root] = notes[root] or rate
			end
		end
	end
	Check("no stood-in name answered by the stub on a hot path again", #back == 0, table.concat(back, ", "))
	local list = {}
	for _, v in pairs(unlisted) do list[#list + 1] = v end
	table.sort(list)
	Check(("every name the stub answers %.1f a frame or more is stood in or listed as not known"):format(HOT), #list == 0,
		table.concat(list, ", "))
	local names = {}
	for root in pairs(notes) do names[#names + 1] = root end
	table.sort(names)
	for _, root in ipairs(names) do
		print(("NOTE stub %s: %.2f a frame, not known: %s"):format(root, notes[root], NOT_KNOWN[root]))
	end
end

print(fails == 0 and "simcoverage: all passed" or ("simcoverage: %d failed"):format(fails))
if fails > 0 then os.exit(1) end
-- luacheck: pop

-- The uncovered-frames finder (Dev/Uncovered.lua, /cine debug uncovered) on
-- the stand-in game, Forever and retail, with the dev .toc:
--   python -I Tools/offline/run.py Tools/offline/uncovered.lua < /dev/null
-- A copy of the case it was made for (2026-12-14): Forever's gamepad UI hangs
-- its LB prompt (RaidTargetingFreeSelection.raidTargetingFooter.inputLegend,
-- unnamed, its art in .promptContainerFrame) on CompactPartyFrame, whose
-- members our rows fade one by one, not the box. Checks: the prompt listed,
-- by its global path, as the game's; a faded member and its parts not; a
-- part ignoring its faded frame's alpha listed; our own frames, windows,
-- tooltips and a box drawing nothing not; the kept list adds it once and a
-- second look finds nothing new; who made a frame read off the call stack;
-- list and clear; the slash command runs. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local GAME = { UIParent = true, CompactPartyFrame = true, CompactPartyFrameMember1 = true,
	RaidTargetingFreeSelection = true, GameMenuFrame = true, GameTooltip = true }

local function RunClient(client)
	print("== " .. client)
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		-- (No other addon: /cine's report of them, as each command starts, counts them.)
		C_AddOns.GetNumAddOns = function() return 0 end
		GetNumAddOns = C_AddOns.GetNumAddOns
	end)
	local M = wow.Methods
	-- (The stand-in's catch-all answers a table for these: the game's own.)
	function M:SetIgnoreParentAlpha(on) self._ignore = on and true or false end
	function M:IsIgnoringParentAlpha() return self._ignore or false end
	function M:GetParentKey() return nil end
	function M:GetRect() return 10, 20, 100, 30 end
	function M:SetAtlas(atlas) self._atlas = atlas end
	function M:GetAtlas() return self._atlas end
	function M:SetFrameStrata(strata) self._strata = strata end
	function M:GetFrameStrata() return self._strata or "MEDIUM" end
	function M:SetAlpha(alpha) self._alpha = alpha end
	function M:GetAlpha() return self._alpha or 1 end
	-- (The game's globals and fields are its own; any other global is an addon's.)
	issecurevariable = function(a, b)
		if b ~= nil then return true end
		if GAME[a] then return true end
		return false, "SomeAddon"
	end
	-- (The game's window lists: the stand-in's catch-all would call every frame one.)
	UIPanelWindows, UISpecialFrames = { GameMenuFrame = { area = "center" } }, {}
	Check("the finder is loaded", type(ns.FindUncovered) == "function" and type(ns.ReportUncovered) == "function")
	local kit = ns.TestKit.Has("uncoveredcheck")
	Check("its in-game test is a kit test with its 6 steps", kit and #kit.steps == 6 and kit.gamepad == true
		and kit.steps[2].key == "rowsfade" and kit.steps[3].key == "squares" and kit.steps[4].key == "real")

	-- Who made a frame, off the call stack.
	local function Stack(...) return table.concat({ ... }, "\n") end
	Check("made by our file: ours", ns.UncoveredMadeByUs(Stack(
		"[string \"@Interface/AddOns/CinematicDev/Dev/Uncovered.lua\"]:40: in function <...>",
		"[string \"@Interface/AddOns/CinematicDev/Frames.lua\"]:120: in function 'Make'")))
	Check("game code our code started: the game's", not ns.UncoveredMadeByUs(Stack(
		"[string \"@Interface/AddOns/Blizzard_CompactRaidFrames/Manager.lua\"]:10: in function <...>",
		"[string \"@Interface/AddOns/CinematicDev/Frames.lua\"]:120: in function 'Load'")))
	Check("another addon's: not ours", not ns.UncoveredMadeByUs(Stack(
		"[string \"@Interface/AddOns/ElvUI/Core.lua\"]:5: in function <...>")))
	Check("nothing on the stack: not ours", not ns.UncoveredMadeByUs(""))
	-- (A secret stack, Forever in a fight 2026-12-16: reading it errored.)
	local SECRET = "[string \"@Interface/AddOns/CinematicDev/Frames.lua\"]:1: secret"
	local realSecret = issecretvalue
	issecretvalue = function(v) return v == SECRET end
	local okSecret, ansSecret = pcall(ns.UncoveredMadeByUs, SECRET)
	Check("a secret stack: not ours, no error", okSecret and ansSecret == false, okSecret and nil or ansSecret)
	local hadDebugstack = debugstack
	debugstack = function() return SECRET end
	Check("the CreateFrame hook survives a secret stack", (pcall(ns.UncoveredOnCreate, "Frame", nil, UIParent)))
	debugstack = hadDebugstack
	issecretvalue = realSecret
	local made = CreateFrame("Frame", "CinematicUncoveredStackProbe", UIParent)
	debugstack = function() return "[string \"@Interface/AddOns/CinematicDev/Options.lua\"]:9: in main chunk" end
	ns.UncoveredOnCreate("Frame", "CinematicUncoveredStackProbe", UIParent)
	Check("the CreateFrame hook marks our frame", ns.uncoveredOurs[made] == true)
	local unnamed = CreateFrame("Frame", nil, UIParent)
	ns.UncoveredOnCreate("Frame", nil, UIParent)
	Check("an unnamed one by the parent's newest child", ns.uncoveredOurs[unnamed] == true)
	-- (qe3e8, 2026-12-23: a parent a tainted hook can't index, x100 errors.)
	local forbidden = setmetatable({}, { __index = function() error("attempted to index a table that cannot be accessed while tainted") end })
	Check("a parent that can't be indexed: no error", (pcall(ns.UncoveredOnCreate, "Frame", nil, forbidden)))
	debugstack = function() return "[string \"@Interface/AddOns/Blizzard_UIParent/UIParent.lua\"]:9: in main chunk" end
	local theirs = CreateFrame("Frame", nil, UIParent)
	ns.UncoveredOnCreate("Frame", nil, UIParent)
	Check("the game's isn't marked", not ns.uncoveredOurs[theirs])
	made:Hide()
	unnamed:Hide()
	theirs:Hide()

	-- Everything the load made hidden: only what's made below is on screen.
	for _, child in ipairs({ UIParent:GetChildren() }) do child:Hide() end

	-- The game's party box, a member our row fades, and the LB prompt on the box.
	local party = CreateFrame("Frame", "CompactPartyFrame", UIParent)
	local member = CreateFrame("Button", "CompactPartyFrameMember1", party)
	member:CreateTexture():SetAtlas("member-health")
	local ignoring = member:CreateTexture()
	ignoring:SetAtlas("member-aggro")
	ignoring:SetIgnoreParentAlpha(true)
	local plainKid = CreateFrame("Frame", nil, member)
	plainKid:CreateTexture():SetAtlas("member-role")
	local wasFaded = ns.IsFaded
	ns.IsFaded = function(frame) return frame == member or wasFaded(frame) end
	local holder = CreateFrame("Frame", "RaidTargetingFreeSelection", UIParent)
	holder:Hide()
	local legend = CreateFrame("Frame", nil, party)
	local container = CreateFrame("Frame", nil, legend)
	legend.promptContainerFrame = container
	container:CreateTexture():SetAtlas("gamepad-legend-slot")
	holder.raidTargetingFooter = { inputLegend = legend }
	-- An empty box, a window, a tooltip, ours.
	local empty = CreateFrame("Frame", nil, UIParent)
	CreateFrame("Frame", nil, empty) -- (empty too)
	local window = CreateFrame("Frame", "GameMenuFrame", UIParent)
	window:SetFrameStrata("DIALOG")
	window:CreateTexture():SetAtlas("menu-bg")
	local tip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
	tip:SetFrameStrata("TOOLTIP")
	tip:CreateTexture():SetAtlas("tip-bg")
	local mine = CreateFrame("Frame", nil, party)
	mine:CreateTexture():SetAtlas("our-overlay")
	ns.uncoveredOurs[mine] = true
	-- A drawing game frame nothing fades, holding a frame a row fades (with a
	-- part that ignores that fade) and a plain drawing child: run qcb4a's case,
	-- the walk stopped at the outer one and never saw the faded one inside.
	local outer = CreateFrame("Frame", "GameHolder", UIParent)
	GAME.GameHolder = true
	outer:CreateTexture():SetAtlas("holder-bg")
	local innerFaded = CreateFrame("Frame", "GameHolderBar", outer)
	GAME.GameHolderBar = true
	innerFaded:CreateTexture():SetAtlas("bar-fill")
	local innerBright = innerFaded:CreateTexture()
	innerBright:SetAtlas("bar-spark")
	innerBright:SetIgnoreParentAlpha(true)
	local outerKid = CreateFrame("Frame", nil, outer)
	outerKid:CreateTexture():SetAtlas("holder-icon")
	local wasFaded2 = ns.IsFaded
	ns.IsFaded = function(frame) return frame == innerFaded or wasFaded2(frame) end
	-- Many children and parts (run q82c4: a frame's 5th child on was never
	-- looked at). A faded frame with five plain children, the sixth ignoring
	-- its fade; a game frame whose only drawing part is its fifth.
	local crowd = CreateFrame("Frame", "GameCrowd", UIParent)
	GAME.GameCrowd = true
	for _ = 1, 5 do CreateFrame("Frame", nil, crowd):CreateTexture():SetAtlas("crowd-plain") end
	local sixth = CreateFrame("Frame", nil, crowd)
	sixth:CreateTexture():SetAtlas("crowd-sixth")
	sixth:SetIgnoreParentAlpha(true)
	local wasFaded3 = ns.IsFaded
	ns.IsFaded = function(frame) return frame == crowd or wasFaded3(frame) end
	local partsFrame = CreateFrame("Frame", "GameParts", UIParent)
	GAME.GameParts = true
	for _ = 1, 4 do partsFrame:CreateTexture():Hide() end
	partsFrame:CreateTexture():SetAtlas("parts-fifth")
	-- A drawing frame of an addon's, named.
	local addon = CreateFrame("Frame", "SomeAddonBar", UIParent)
	addon:CreateTexture():SetAtlas("addon-bar")
	-- Faded by us though no row's frame (run q9b1e listed them, 2026-12-16):
	-- the XP bar's slot, its art faded by its stand-in (StatusBars.lua), and a
	-- part we detach to fade apart (the minimap header's art), in a faded frame.
	local manager = CreateFrame("Frame", "StatusTrackingBarManager", UIParent)
	GAME.StatusTrackingBarManager = true
	local slot = CreateFrame("Frame", "MainStatusTrackingBarContainer", manager)
	GAME.MainStatusTrackingBarContainer = true
	slot:CreateTexture():SetAtlas("UI-HUD-ExperienceBar-Frame")
	local cluster = CreateFrame("Frame", "GameCluster", UIParent)
	GAME.GameCluster = true
	local headerArt = cluster:CreateTexture()
	headerArt:SetAtlas("ui-hud-minimap-header-button")
	headerArt:SetIgnoreParentAlpha(true)
	local wasDetached, wasFaded4 = ns.IsOwnDetached, ns.IsFaded
	ns.IsOwnDetached = function(region) return region == headerArt or wasDetached(region) end
	ns.IsFaded = function(frame) return frame == cluster or wasFaded4(frame) end
	-- No place on screen (the bags' currency box before a bag opens).
	local unplaced = CreateFrame("Frame", "GameUnplaced", UIParent)
	GAME.GameUnplaced = true
	unplaced:CreateTexture():SetAtlas("common-currencybox-left")
	unplaced.GetRect = function() return nil end

	CinematicDB.uncoveredSeen = nil
	local result
	ns.FindUncovered(function(res) result = res end, { now = true, watch = { [plainKid] = true } })
	Check("the look finished", result ~= nil and result.found ~= nil)
	local found = result and result.found or {}
	local function Listed(f)
		for _, item in ipairs(found) do
			if item.frame == f then return item end
		end
	end
	for _, item in ipairs(found) do
		print(("  found: %s [%s] %s, %s"):format(item.hint or item.path, tostring(item.owner), item.why, tostring(item.art)))
	end
	local item = Listed(container)
	Check("the LB prompt is listed", item ~= nil)
	Check("by its global path", item and item.hint == "RaidTargetingFreeSelection.raidTargetingFooter.inputLegend.promptContainerFrame",
		item and item.hint)
	Check("as the game's", item and item.owner == "game", item and item.owner)
	Check("its path from the named box", item and item.path:find("^CompactPartyFrame%.") ~= nil, item and item.path)
	Check("the box holding it isn't listed (it draws nothing)", not Listed(legend) and not Listed(party))
	Check("the faded member isn't", not Listed(member))
	Check("nor its plain child", not Listed(plainKid))
	Check("which was looked at (watch)", result and result.counts.watched[plainKid] == true)
	Check("a drawing frame nothing fades is listed", Listed(outer) ~= nil)
	Check("its plain drawing child isn't again (one line a box)", not Listed(outerKid))
	Check("the faded frame inside it isn't", not Listed(innerFaded))
	item = Listed(innerBright)
	Check("but its part ignoring its fade is (the walk goes on inside a listed frame)",
		item and item.why:find("ignoring", 1, true) ~= nil, item and item.why)
	item = Listed(sixth)
	Check("a faded frame's 6th child ignoring its fade is listed", item and item.why:find("ignores", 1, true) ~= nil,
		item and item.why)
	item = Listed(partsFrame)
	Check("a frame drawing only with its 5th part is listed", item and item.art == "atlas parts-fifth", item and item.art)
	local explain = ns.UncoveredExplain(innerFaded)
	Check("explain: a line a frame from UIParent down", #explain == 2 and explain[1]:find("GameHolder: draws", 1, true)
		and explain[2]:find("faded", 1, true), table.concat(explain, " / "))
	item = Listed(ignoring)
	Check("its part ignoring the fade is", item and item.why:find("ignoring", 1, true) ~= nil, item and item.why)
	Check("an empty box isn't", not Listed(empty))
	Check("a window isn't", not Listed(window))
	Check("a tooltip isn't", not Listed(tip))
	Check("ours isn't", not Listed(mine))
	item = Listed(addon)
	Check("an addon's frame is, as its", item and item.owner == "SomeAddon", item and item.owner)
	Check("the XP bar's slot isn't (its stand-in fades its art)", not Listed(slot) and not Listed(manager))
	Check("a part we detach to fade isn't", not Listed(headerArt))
	Check("a frame with no place on screen isn't", not Listed(unplaced))
	Check("counted what it passed over", result and result.counts.windows >= 2 and result.counts.ours >= 1,
		result and ("windows %d, ours %d"):format(result.counts.windows, result.counts.ours))
	Check("all new the first time", result and result.new == #found, result and result.new)
	local key = "RaidTargetingFreeSelection.raidTargetingFooter.inputLegend.promptContainerFrame | atlas gamepad-legend-slot"
	local saved = CinematicDB.uncoveredSeen and CinematicDB.uncoveredSeen[key]
	Check("kept, with its situation", saved and saved.times == 1 and next(saved.where) ~= nil, saved and next(saved.where))

	local again
	ns.FindUncovered(function(res) again = res end, { now = true })
	Check("a second look: nothing new", again and again.new == 0, again and again.new)
	Check("seen twice", saved and saved.times == 2, saved and saved.times)
	local stand
	ns.FindUncovered(function(res) stand = res end, { now = true, noSave = true })
	Check("noSave leaves the list", stand and saved.times == 2)

	-- A slice at a time, through the slash command.
	local printed = {}
	local wasPrint = ns.Print
	ns.Print = function(text) printed[#printed + 1] = tostring(text) end
	ns.HandleSlash("debug uncovered")
	Check("the slash command starts a look", printed[1] and printed[1]:find("looking", 1, true) ~= nil, printed[1])
	local driver
	for _, f in ipairs(wow.frames) do
		if f:GetScript("OnUpdate") and not f:GetName() then driver = f end
	end
	for _ = 1, 50 do
		local fn = driver and driver:GetScript("OnUpdate")
		if not fn then break end
		fn(driver, 0.016)
	end
	local summary
	for _, line in ipairs(printed) do
		if line:find("drawing with nothing fading", 1, true) then summary = line end
	end
	Check("it finishes and says so", summary ~= nil, summary)
	local logged = 0
	for _, line in ipairs(ns.db.log or {}) do
		if line:find("uncovered: ", 1, true) then logged = logged + 1 end
	end
	Check("each in the log", logged >= #found + 1, logged)
	ns.HandleSlash("debug uncovered list")
	Check("list says how many", printed[#printed]:find("seen across runs", 1, true) ~= nil, printed[#printed])
	ns.HandleSlash("debug uncovered clear")
	Check("clear forgets them", CinematicDB.uncoveredSeen == nil)
	ns.Print = wasPrint
	ns.IsFaded = wasFaded
	ns.IsOwnDetached = wasDetached
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "uncovered: all PASS" or ("uncovered: %d FAIL"):format(fails))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop

-- /cine debug bartaint: which game fields an addon wrote (issecurevariable) on
-- the action bars and on what the spellbook's OnShow reads before it shows
-- every bar's grid (Blizzard_PlayerSpellsFrame.lua:42-53). Opened in a fight
-- (2026-11-24), every MultiBar's SetFrameStrata, buttons' SetShown and
-- HideBase/ShowBase was blocked as CinematicDev's, from the first bar on: the
-- run was tainted before MultiActionBar_ShowAllGrids, so a field it read (or a
-- global it called) was ours. Nothing to do: it scans, logs each tainted
-- field with who wrote it, and fails on any written by Cinematic.
-- Step threatcvar (2026-12-12, Tools/tests/threat-percent.md) is a probe of the
-- same kind for the target frame: does our SetCVar of threatShowNumeric leave
-- the game's kept copy of it (CVarCallbackRegistry.cvarValueCache) ours?
local _, ns = ...
if not (ns.TestKit and ns.BarTaintScan) then return end

-- (The scan: Dev/BarTaintCatch.lua, shared with the dev copy's catch on the
-- first blocked bar call.)
local function Scan(depth) return ns.BarTaintScan(depth) end

-- A field we taint on purpose, on a table of ours: proves the scan sees taint.
local control = {}
local function Control(r)
	control.mine = true
	local ok, secure, who = pcall(issecurevariable, control, "mine")
	r:Log(("control: a field we wrote reads secure=%s by %s (ok %s)"):format(tostring(secure), tostring(who), tostring(ok)))
	return ok and secure == false
end

local function Report(r, list, label)
	local keys, ours = {}, 0
	for path, who in pairs(list) do
		keys[#keys + 1] = path
		if who:find("^Cinematic") then ours = ours + 1 end
	end
	table.sort(keys)
	r:Log(("%s: %d tainted field(s), %d by Cinematic"):format(label, #keys, ours))
	for i = 1, math.min(#keys, 80) do r:Log(("    %s  (by %s)"):format(keys[i], list[keys[i]])) end
	if r.charInfo then -- (the control step: fields of ours are what it expects, so no verdict)
		r:Log(label .. ": INFO, the control: fields by Cinematic are expected here")
		return
	end
	r:Verdict(ours == 0, label .. ": no bar, spellbook or micro button field written by Cinematic")
end

-- What the character window's OnShow reads (Camelot/CharacterFrame.lua:710-735):
-- its frames, the player's and pet's bars, the micro buttons, the window manager.
local CHAR_ROOTS = { "CharacterFrame", "PaperDollFrame", "PlayerFrame", "PetFrame", "PetFrameHealthBar",
	"PetFrameManaBar", "CharacterMicroButton", "MicroMenu", "FramePositionDelegate", "UIPanelWindows",
	"GameMenuFrame", "SettingsPanel", "PlayerSpellsFrame", "TargetFrame", "FocusFrame" }
local CHAR_GLOBALS = { "UpdateMicroButtons", "PlayerFrame_GetHealthBar", "PlayerFrame_GetManaBar",
	"PlayerFrame_GetAlternatePowerBar", "UnitPVPName", "ShowUIPanel", "HideUIPanel", "ToggleCharacter",
	"PlaySound", "FrameUtil" }
local function CharScan(extra) -- (extra: more frame names to walk, a window's own)
	if type(issecurevariable) ~= "function" then return nil end
	local list, seen = {}, {}
	local function Walk(t, path, depth)
		if seen[t] or depth < 1 then return end
		seen[t] = true
		pcall(function()
			for key, value in pairs(t) do
				local name = path .. (type(key) == "string" and ("." .. key) or ("[" .. tostring(key) .. "]"))
				if type(key) == "string" then
					local ok, secure, who = pcall(issecurevariable, t, key)
					if ok and not secure then list[name] = tostring(who or "?") end
				end
				if type(value) == "table" and not (issecretvalue and issecretvalue(value)) then
					Walk(value, name, depth - 1)
				end
			end
		end)
	end
	for _, name in ipairs(CHAR_GLOBALS) do
		local ok, secure, who = pcall(issecurevariable, name)
		if ok and not secure then list["_G." .. name] = tostring(who or "?") end
	end
	for _, name in ipairs(CHAR_ROOTS) do
		local t = _G[name]
		if type(t) == "table" then Walk(t, name, 2) end
	end
	for _, name in ipairs(extra or {}) do
		local t = _G[name]
		if type(t) == "table" then Walk(t, name, 2) end
	end
	-- (The player's bars the OnShow gets through functions, not names.)
	for _, getter in ipairs({ "PlayerFrame_GetHealthBar", "PlayerFrame_GetManaBar" }) do
		local ok, bar = pcall(_G[getter] or function() end)
		if ok and type(bar) == "table" then Walk(bar, getter .. "()", 2) end
	end
	-- (The window manager's slots: a slot set to nil is gone from pairs.)
	if type(_G.FramePositionDelegate) == "table" then
		for _, key in ipairs({ "left", "center", "right", "doublewide", "fullscreen" }) do
			local ok, secure, who = pcall(issecurevariable, _G.FramePositionDelegate, key)
			if ok and not secure then list["FramePositionDelegate." .. key .. " (slot)"] = tostring(who or "?") end
		end
	end
	return list
end

-- The fields new since `base`, reported (Report's verdict, only those); returns the new full scan.
local function CharNew(r, base, label)
	local now = CharScan() or {}
	local fresh = {}
	for path, who in pairs(now) do
		if not base[path] then fresh[path] = who end
	end
	Report(r, fresh, label .. " (new since the step before)")
	return now
end

-- The TextStatusBar.lua:110 errors so far, and the newest one's own frames (the kit
-- merges the same message, so only the newest stack is kept: read it after each
-- action). Which call came from the open (ShowStatusBarText), the close
-- (HideStatusBarText) or something else. (Run 2's x4 were all read as "the
-- control's" with only the first stack seen: the close's, not the open's.)
local function Compare110()
	local n, stack = 0, nil
	for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
		if type(entry.message) == "string" and entry.message:find("TextStatusBar.lua:110", 1, true) then
			n = n + (entry.count or 1)
			stack = entry.stack
		end
	end
	return n, stack
end
local function Said110(r, label, before)
	local n, stack = Compare110()
	local kinds = {}
	for line in tostring(stack or ""):gmatch("[^\n]+") do
		local fn = line:match("in function '([^']+)'") or line:match("CharacterFrame%.lua%]?:(%d+)")
		if fn and (fn:find("StatusBarText") or fn:find("^%d+$") or fn == "SetUIPanel" or fn == "ShowUIPanel"
			or fn == "HideUIPanel" or fn == "ToggleCharacter") then kinds[#kinds + 1] = fn end
	end
	r:Log(("%s: %d new TextStatusBar.lua:110 error(s) (newest by %s)"):format(label, n - (before or 0),
		#kinds > 0 and table.concat(kinds, " < ") or "no stack kept"))
	return n
end

-- One window opened from our code the way a player-facing feature does (B115's
-- class: the reload restore opened the character window and left the player's bars
-- ours). Scans the shared roots and the window's own before and after, reports the
-- shared ones (a verdict: the window must leave none ours) and the window's own
-- (INFO), counts TextStatusBar.lua:110 errors from the open, then closes it.
local function UnderOwn(path, ownNames)
	for _, name in ipairs(ownNames) do
		local rest = path:sub(#name + 1, #name + 1)
		if path:sub(1, #name) == name and (rest == "." or rest == "[" or rest == "") then return true end
	end
	return false
end
local function AnyShown(ownNames)
	for _, name in ipairs(ownNames) do
		local frame = _G[name]
		if frame and frame.IsShown and ns.Flag(frame:IsShown()) then return true end
	end
	return false
end
-- (direct: a second way to open it, tried when the first showed nothing, so the log says why.)
local function WinRun(r, label, ownNames, open, close, direct)
	local base = CharScan(ownNames) or {}
	local before = Compare110()
	local ok, err = pcall(open)
	r:Sleep(1)
	local shown = AnyShown(ownNames)
	if not ok then r:Log(("%s: the open raised %s"):format(label, tostring(err))) end
	if not shown then
		local parts = {}
		for _, name in ipairs(ownNames) do
			parts[#parts + 1] = ("_G.%s is a %s"):format(name, type(_G[name]))
		end
		r:Log(label .. ": did not show after the restore's open: " .. table.concat(parts, ", "))
		if direct then
			local ok2, err2 = pcall(direct)
			r:Sleep(1)
			shown = AnyShown(ownNames)
			r:Log(("%s: our own direct open: ok %s%s, shown %s"):format(label, tostring(ok2),
				ok2 and "" or (" (" .. tostring(err2) .. ")"), tostring(shown)))
		end
		if not shown then
			pcall(close)
			return
		end
	end
	local now = CharScan(ownNames) or {}
	local own, shared = {}, {}
	for path, who in pairs(now) do
		if not base[path] then (UnderOwn(path, ownNames) and own or shared)[path] = who end
	end
	local ownCount = 0
	for _, who in pairs(own) do if who:find("^Cinematic") then ownCount = ownCount + 1 end end
	r:Log(("%s: its own fields now ours: %d (INFO, the window's own state)"):format(label, ownCount))
	Report(r, shared, label .. ": shared roots (bars, window manager, micro buttons)")
	local after = Said110(r, label .. " open", before)
	r:Verdict(after - before == 0, label .. ": opened from our code with no secret-compare error")
	pcall(close)
	r:Sleep(0.5)
end
-- (A window's entry in the restore's list, opened with no pcall around it but ours:
-- its addon loaded first, then its own open or ShowUIPanel.)
local function WinDirect(window)
	local name = window[1]
	if window.addon then
		local load = C_AddOns and C_AddOns.LoadAddOn or _G.LoadAddOn
		if load then load(window.addon) end
	end
	if window.open then window.open() elseif _G[name] then ShowUIPanel(_G[name]) end
end
local function CloseFrame(name)
	return function()
		local frame = _G[name]
		if frame and frame.IsShown and ns.Flag(frame:IsShown()) then HideUIPanel(frame) end
	end
end

-- The game keeps its own copy of some settings (Blizzard_SharedXMLBase
-- CvarUtil.lua) and reads the copy while it draws. Whose it is now.
local THREAT = "threatShowNumeric"
local TargetFrame, CVarCallbackRegistry = _G.TargetFrame, _G.CVarCallbackRegistry
local function ThreatCopy(r, label)
	local cache = CVarCallbackRegistry and CVarCallbackRegistry.cvarValueCache
	if type(cache) ~= "table" then
		r:Log(label .. ": no CVarCallbackRegistry.cvarValueCache on this client")
		return nil
	end
	local ok, secure, who = pcall(issecurevariable, cache, THREAT)
	local value = rawget(cache, THREAT)
	r:Log(("%s: setting %s, the game's copy %s, secure=%s by %s (ok %s)"):format(label, tostring(GetCVar(THREAT)),
		tostring(value), tostring(secure), tostring(who), tostring(ok)))
	if not ok then return nil end
	return secure and true or false, value
end

-- TargetFrame's own fields an addon wrote, by name, and who.
local function TargetFields()
	local list = {}
	for key in pairs(TargetFrame) do
		if type(key) == "string" then
			local ok, secure, who = pcall(issecurevariable, TargetFrame, key)
			if ok and not secure then list[key] = tostring(who) end
		end
	end
	return list
end

-- The bags' click path (Tools/tests/bag-click-taint.md): a right-click on a bag
-- item runs ContainerFrameItemButton_OnClick (ContainerFrame.lua:1503), which
-- reads the windows and tables below and then C_Container.UseContainerItem. A
-- player: "blocked from performing an action only permitted by the Blizzard UI"
-- clicking a potion in the bag in a fight, fine from an action bar. Any field
-- there that our code (or game code running under ours) wrote blocks it.
local BAG_ROOTS = { "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame2", "ContainerFrame3",
	"ContainerFrame4", "ContainerFrame5", "ContainerFrame6", "ContainerFrameSettingsManager", "ItemButtonUtil",
	"MerchantFrame", "BankFrame", "StackSplitFrame", "MailFrame", "TradeFrame", "AuctionHouseFrame", "ItemUpgradeFrame" }
local BAG_GLOBALS = { "ToggleAllBags", "OpenAllBags", "CloseAllBags", "CloseBag", "OpenBag", "ToggleBag",
	"ContainerFrame_OnShow", "ContainerFrame_OnHide", "ContainerFrameItemButton_OnClick", "ContainerFrameItemButtonMixin",
	"ContainerFrameMixin", "BaseContainerFrameMixin", "UpdateContainerFrameAnchors", "ContainerFrame_UpdateAll",
	"MerchantFrame_ResetRefundItem" }
local function BagScan()
	if type(issecurevariable) ~= "function" then return nil end
	local list, seen = {}, {}
	local function Walk(t, path, depth)
		if seen[t] or depth < 1 then return end
		seen[t] = true
		pcall(function()
			for key, value in pairs(t) do
				local name = path .. (type(key) == "string" and ("." .. key) or ("[" .. tostring(key) .. "]"))
				if type(key) == "string" then
					local ok, secure, who = pcall(issecurevariable, t, key)
					if ok and not secure then list[name] = tostring(who or "?") end
				end
				if type(value) == "table" and not (issecretvalue and issecretvalue(value)) then
					Walk(value, name, depth - 1)
				end
			end
		end)
	end
	for _, name in ipairs(BAG_GLOBALS) do
		local ok, secure, who = pcall(issecurevariable, name)
		if ok and not secure then list["_G." .. name] = tostring(who or "?") end
	end
	for _, name in ipairs(BAG_ROOTS) do
		local t = _G[name]
		if type(t) == "table" then
			Walk(t, name, 2)
			-- (The item buttons the click reads, one level: bagID, containerFrame, ...)
			if type(t.EnumerateValidItems) == "function" then
				pcall(function()
					for i, button in t:EnumerateValidItems() do
						if type(button) == "table" then Walk(button, name .. ".item" .. i, 1) end
					end
				end)
			end
		end
	end
	return list
end
-- A bag click, seen by a post-hook on the game's own click function (a post-hook
-- leaves the click untainted). q6603 (2026-12-23) woke on UNIT_SPELLCAST_SUCCEEDED,
-- the warlock's own Corruption (spell 172), and passed without a click: only this
-- counts as a click now, or a blocked action.
local bagClicks = 0
if type(_G.ContainerFrameItemButton_OnClick) == "function" then
	hooksecurefunc("ContainerFrameItemButton_OnClick", function() bagClicks = bagClicks + 1 end)
end
-- Waits for the player's right-click on a bag item; returns "click" or "blocked", and the click count.
local function WaitBagClick(r, text)
	local _, blocked0 = ns.TestKit.Counts()
	local clicks0 = bagClicks
	r:WaitFor(text, { check = function()
		local _, blocked = ns.TestKit.Counts()
		return bagClicks > clicks0 or blocked > blocked0
	end })
	local _, blocked = ns.TestKit.Counts()
	r:Log(("bag clicks seen %d, blocked actions %d (since asked)"):format(bagClicks - clicks0, blocked - blocked0))
	return (blocked > blocked0) and "blocked" or "click", bagClicks - clicks0
end
local function BagsShown()
	for _, name in ipairs({ "ContainerFrameCombinedBags", "ContainerFrame1" }) do
		local frame = _G[name]
		if frame and frame.IsShown and ns.Flag(frame:IsShown()) then return true end
	end
	return false
end

ns.TestKit.Define({
	name = "bartaint", key = "barTaintTest", title = "Action bars: fields we tainted",
	about = "opening the spellbook in a fight blocked every action bar call as ours: which bar or spellbook field we wrote",
	settings = { "loadQoL", "handleQuality", "talentLink", "talentCalc", "reloadKeepWindows", "dragPanels" },
	cvars = { "threatShowNumeric", "threatWarning" },
	putBack = function(extra)
		if extra[THREAT] == nil then return end
		SetCVar(THREAT, extra[THREAT])
		return THREAT .. " back to " .. tostring(GetCVar(THREAT))
	end,
	cineMode = true, -- (left on: the bars fade in CineMode, which may be what taints them)
	steps = {
		{ key = "scan", title = "scan the bars, spellbook and micro buttons (nothing to do)", proven = "qeab4 2026-11-24 1/1", run = function(r)
			r:Fields("state", {
				combat = function() return InCombatLockdown() end,
				spellsLoaded = function() return PlayerSpellsFrame ~= nil end,
				abStyle = function() return ns.StyleOn and ns.StyleOn("abStyle") end,
			})
			local list = Scan()
			if not list then return r:Skip("no issecurevariable on this client") end
			Report(r, list, "before the spellbook")
		end },
		-- (Run 1, 2026-11-24: 0 tainted right after a /reload, the spellbook not
		-- loaded yet: the field is written later. So: open it as you did in the
		-- fight, and scan again, its window walked deeper.)
		{ key = "book", title = "open the spellbook as you did in the fight (your one action)", proven = "q6dca 2026-11-24 1/1", run = function(r)
			r:WaitFor("Open the spellbook the way you did in the fight (its key, or the menu button). Out of a fight is fine.",
				{ check = function() return PlayerSpellsFrame and PlayerSpellsFrame:IsShown() end })
			r:Sleep(0.5)
			r:Shot("spellbook open")
			-- (Left open: closing it from our code would be ours, not the game's.)
			Report(r, Scan(3), "with the spellbook open")
		end },
		-- (Run 2: 0 tainted with the spellbook open too. Yet at 18:53 the game's
		-- own ACTIONBAR_SLOT_CHANGED handler, which starts clean, was blocked on
		-- MultiBarBottomLeft x3: in that session a field it reads was ours, and
		-- a /reload cleared it. So: play as usual, and the moment the game
		-- blocks an action bar call, scan then, while the taint is there.)
		-- (Run 4, qee69: the watch logged the spellbook opened through our Menu
		-- Wheel (SecureHandlers > SecureTemplates click > the micro button's
		-- Click > TogglePlayerSpellsFrame), out of a fight, so nothing blocked.
		-- Here: the same in a fight, counting the blocked bar calls. Blocked =
		-- the wheel's path is the tainted one; none = it's ruled out.)
		-- (Run 5, qc754: the wheel's spellbook in a fight blocked nothing. The
		-- saved 18:48 stack went deeper: the micro button's click > ShowUIPanel
		-- > its center branch > SetUIPanel > Show, which reads the window
		-- manager's slots. Our Menu Wheel's Game Menu slot runs CloseAllWindows,
		-- HideUIPanel and ShowUIPanel(GameMenuFrame) from our code: if that
		-- leaves FramePositionDelegate's slots ours, the next window shown
		-- there runs tainted. Here: open and close the Game Menu that way, scan.)
		{ key = "gamemenu", title = "open the Game Menu from the Menu Wheel, then close it (your one action)", run = function(r)
			-- (Run 6, q69e3: 0, but closed slots weren't checked (nil = gone from
			-- pairs) and no control showed the scan sees taint at all.)
			r:Verdict(Control(r), "control: the scan sees a field we wrote as tainted")
			local before = Scan(1)
			local n = 0
			for path, who in pairs(before or {}) do
				n = n + 1
				r:Log(("    at the start: %s (by %s)"):format(path, who))
			end
			r:Log(("at the start: %d tainted"):format(n))
			r:WaitFor("Open the Game Menu from Cinematic's Menu Wheel (its gear slot), then close it with Escape.",
				{ check = function()
					r.sawMenu = r.sawMenu or (GameMenuFrame and GameMenuFrame:IsShown())
					return r.sawMenu and not GameMenuFrame:IsShown()
				end })
			r:Sleep(0.5)
			local list = Scan(1)
			for path in pairs(before or {}) do list[path] = nil end
			Report(r, list, "after the wheel's Game Menu (new since the step began)")
		end },
		{ key = "wheel", title = "in a fight, open the spellbook from the Menu Wheel (your one action)",
			proven = "qc754 2026-11-24 1/1", run = function(r)
			local blocked, seen = 0, {}
			local counter = CreateFrame("Frame")
			counter:RegisterEvent("ADDON_ACTION_BLOCKED")
			counter:SetScript("OnEvent", function(_, _, addon, fn)
				if type(fn) == "string" and (fn:find("MultiBar") or fn:find("ActionButton")) then
					blocked = blocked + 1
					if #seen < 5 then seen[#seen + 1] = tostring(addon) .. " " .. fn end
				end
			end)
			local book = _G.PlayerSpellsFrame
			if book and book:IsShown() then
				r:WaitFor("Close the spellbook first.", { check = function() return not book:IsShown() end })
			end
			local shownBy
			if book then
				book:HookScript("OnShow", function()
					if not shownBy then shownBy = (debugstack(2, 12, 0) or "?"):gsub("\n$", "") end
				end)
			end
			r:WaitFor("Get in a fight, then open the spellbook from Cinematic's Menu Wheel (not its key).",
				{ check = function()
					local b = _G.PlayerSpellsFrame
					return b and b:IsShown() and InCombatLockdown()
				end })
			r:Sleep(1)
			counter:UnregisterAllEvents()
			r:Log("opened in a fight, by:\n" .. tostring(shownBy or "(not caught: the window loaded during the step)"))
			r:Log(("%d action bar call(s) blocked as an addon's"):format(blocked))
			for _, line in ipairs(seen) do r:Log("    " .. line) end
			r:Shot("spellbook open in a fight")
			r:Verdict(blocked == 0, "the spellbook opened from the Menu Wheel in a fight blocks no action bar call")
		end },
		{ key = "watch", title = "play till an action bar call is blocked (fights, spellbook; any length)",
			proven = "left out: qee69 2026-11-24 found the wheel path", run = function(r)
			local base = Scan(3)
			local n = 0
			for _ in pairs(base or {}) do n = n + 1 end
			r:Log(("watch: %d tainted field(s) at the start"):format(n))
			-- (The user didn't open the spellbook at 18:48, yet its OnShow ran: so
			-- log who shows it, each time, with the stack and the fight state.)
			local function HookBook()
				local book = _G.PlayerSpellsFrame
				if not book or r.bookHooked then return end
				r.bookHooked = true
				book:HookScript("OnShow", function()
					if r.stopped then return end
					r:Log(("spellbook shown: combat %s, lockdown %s, by:\n%s"):format(
						tostring(ns.Flag(UnitAffectingCombat("player"))), tostring(InCombatLockdown()),
						(debugstack(2, 20, 0) or "?"):gsub("\n$", "")))
				end)
				r:Log("watch: hooked the spellbook's OnShow")
			end
			HookBook()
			if not r.bookHooked then
				local loader = CreateFrame("Frame")
				loader:RegisterEvent("ADDON_LOADED")
				loader:SetScript("OnEvent", function(self, _, name)
					if name ~= "Blizzard_PlayerSpells" then return end
					self:UnregisterAllEvents()
					r:Log(("Blizzard_PlayerSpells loaded: combat %s, by:\n%s"):format(tostring(InCombatLockdown()),
						(debugstack(2, 20, 0) or "?"):gsub("\n$", "")))
					HookBook()
				end)
			end
			r:WaitFor("Play as usual (fights, level ups, drag spells). The test logs who opens the spellbook and scans the moment the game blocks an action bar call.",
				{ events = { "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }, filter = function(_, addon, fn)
					r:Log(("blocked: %s %s"):format(tostring(addon), tostring(fn)))
					return type(fn) == "string" and (fn:find("MultiBar") or fn:find("ActionButton")
						or fn:find("MainActionBar") or fn:find("MainMenuBar")) ~= nil
				end })
			local list = Scan(3)
			for path in pairs(base or {}) do list[path] = nil end -- (new since the start only)
			Report(r, list, "the moment a bar call was blocked (new since the start)")
			r:Fields("then", {
				combat = function() return InCombatLockdown() end,
				book = function() return PlayerSpellsFrame and PlayerSpellsFrame:IsShown() end,
				cineMode = function() return ns.IsCineModeOn() end,
			})
		end },
		-- Player report 2026-12-21 (B115, Forever): their own character key gave 52x
		-- TextStatusBar.lua:110 "compare a secret number, tainted by Cinematic". The
		-- window's OnShow (Camelot/CharacterFrame.lua:710) reads the panel
		-- manager, the micro buttons and the player's bars before :729. Each
		-- step does what one of our features does from our code, out of a
		-- fight, and scans what that read for fields we wrote (new since the
		-- step before). The last asks for your own character key, one press,
		-- and counts the TextStatusBar errors. No known fix yet: the
		-- verdicts only name which step first leaves a field ours.
		{ key = "charscan", title = "the character window's roots: scan and setup (nothing to do)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			r:Verdict(Control(r), "control: the scan sees a field we wrote as tainted")
			r:Fields("setup", {
				talentLink = function() return ns.Setting("talentLink") end,
				talentCalc = function() return ns.Setting("talentCalc") end,
				reloadKeepWindows = function() return ns.Setting("reloadKeepWindows") end,
				dragPanels = function() return ns.Setting("dragPanels") end,
				centerPanels = function() return ns.Setting("centerPanels") end,
				gamepadUI = function() return ns.IsGamePadOn and ns.IsGamePadOn() end,
				characterShown = function() return CharacterFrame and CharacterFrame:IsShown() end,
			})
			local list = CharScan()
			if not list then return r:Skip("no issecurevariable on this client") end
			r.charBase = list
			Report(r, list, "the character window's roots at the start")
		end },
		{ key = "charsettings", title = "open and close our settings as our code does (nothing to do)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if not r.charBase then return r:Skip("no scan to compare with (charscan first)") end
			pcall(ns.OpenOptions)
			r:Sleep(1)
			if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
			r:Sleep(0.5)
			r.charBase = CharNew(r, r.charBase, "after our settings opened and closed")
		end },
		{ key = "chartalents", title = "show and hide the talents window from our code, as the Talent buttons do (nothing to do)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if not r.charBase then return r:Skip("no scan to compare with (charscan first)") end
			if not _G.PlayerSpellsFrame and _G.PlayerSpellsFrame_LoadUI then pcall(_G.PlayerSpellsFrame_LoadUI) end
			local frame = _G.PlayerSpellsFrame or _G.PlayerTalentFrame or _G.TalentFrame
			if not frame then return r:Skip("no talents window on this client") end
			pcall(ShowUIPanel, frame)
			r:Sleep(1)
			pcall(HideUIPanel, frame)
			r:Sleep(0.5)
			r.charBase = CharNew(r, r.charBase, "after the talents window shown and hidden by us")
		end },
		{ key = "chargamemenu", title = "show and hide the Game Menu as the Menu Wheel's slot does (nothing to do)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if not (r.charBase and GameMenuFrame) then return r:Skip("no scan to compare with, or no Game Menu") end
			pcall(ShowUIPanel, GameMenuFrame)
			r:Sleep(1)
			pcall(HideUIPanel, GameMenuFrame)
			r:Sleep(0.5)
			r.charBase = CharNew(r, r.charBase, "after the Game Menu shown and hidden by us")
		end },
		{ key = "charkey", title = "press your own character key once (your one action)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if CharacterFrame and CharacterFrame:IsShown() then
				r:WaitFor("Close the character window first.", { check = function() return not CharacterFrame:IsShown() end })
			end
			local function Count()
				local n = 0
				for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
					if type(entry.message) == "string" and entry.message:find("TextStatusBar.lua:110", 1, true) then
						n = n + (entry.count or 1)
					end
				end
				return n
			end
			local before = Count()
			r:WaitFor("Press your own character key (not the micro button, not the Menu Wheel). Then leave the window open.",
				{ check = function() return CharacterFrame and CharacterFrame:IsShown() end })
			r:Sleep(1.5)
			r:Shot("character window by your key")
			local errors = Count() - before
			r:Log(("TextStatusBar.lua:110 errors from the key: %d"):format(errors))
			r.charBase = CharNew(r, r.charBase or {}, "with the character window open from your key")
			r:Verdict(errors == 0, "the character key opened the window with no secret-compare error after our settings, talents and Game Menu opens")
		end },
		-- Run 1 (q0ea6) was clean but the Quality of life page was OFF (handleQuality is
		-- off in every profile), so talentLink, talentCalc, reloadKeepWindows and
		-- dragPanels read false and their code never ran. Run 2: the page and those
		-- features on (put back at the end), their own entry points where we can call
		-- them, then the same key press, then the one call known to taint
		-- (ToggleCharacter from our code, what Reload.lua's restore does) as the
		-- control: its key press should give the player's error.
		-- Run 2 (qc397): Quality of Life was left out in the test profile (loadQoL off:
		-- qolLoaded=false, no ToggleTalentCalc), so charqol failed its setup check.
		-- charload loads it first, one Reload (put back at the end, as the wheel
		-- test does), and charqol then needs it.
		{ key = "charload", title = "Quality of Life loaded (one Reload if it is left out)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if ns.ModuleLoaded and ns.ModuleLoaded("qol") then return r:Log("Quality of Life already loaded") end
			r:Set("loadQoL", true)
			r:WaitFor("Click Reload, to load Quality of Life (switched off again at the end).",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "charqol", title = "turn the Quality of life page and its window features on, scan (nothing to do)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if not (ns.ModuleLoaded and ns.ModuleLoaded("qol")) then
				return r:Abort("Quality of Life not loaded (charload first): none of its features exist")
			end
			for _, key in ipairs({ "handleQuality", "talentLink", "talentCalc", "reloadKeepWindows", "dragPanels" }) do
				r:Set(key, true)
			end
			r:Sleep(0.5)
			r:Fields("setup now", {
				handleQuality = function() return ns.Setting("handleQuality") end,
				talentLink = function() return ns.Setting("talentLink") end,
				talentCalc = function() return ns.Setting("talentCalc") end,
				reloadKeepWindows = function() return ns.Setting("reloadKeepWindows") end,
				dragPanels = function() return ns.Setting("dragPanels") end,
				qolLoaded = function() return ns.ModuleLoaded and ns.ModuleLoaded("qol") end,
				calcCall = function() return type(ns.ToggleTalentCalc) end,
				-- (The Menu wheel's character slot: with an OnClick on the game's button the wheel clicks it, secure; without, our ToggleCharacter, MenuWheel.lua:550.)
				charMicroOnClick = function() return _G.CharacterMicroButton and _G.CharacterMicroButton:GetScript("OnClick") ~= nil end,
				gamepadUI = function() return ns.IsGamePadOn and ns.IsGamePadOn() end,
			})
			r:Verdict(ns.Setting("talentCalc") and ns.Setting("dragPanels") and ns.Setting("reloadKeepWindows"),
				"the features read ON now (else this run tests nothing)")
			r.charBase = CharScan()
			if not r.charBase then return r:Skip("no issecurevariable on this client") end
			Report(r, r.charBase, "the character window's roots with the features on")
		end },
		{ key = "chartalcalc", title = "Talent calculator opened, then Back to talents as its button does (nothing to do)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if not r.charBase then return r:Skip("no scan to compare with (charqol first)") end
			if not ns.ToggleTalentCalc then return r:Skip("no Talent calculator on this client") end
			ns.ToggleTalentCalc()
			r:Sleep(1)
			r.charBase = CharNew(r, r.charBase, "after the Talent calculator opened")
			-- (BackToTalents, TalentCalc.lua:996: the calculator hides, then the class talents tab opens.)
			pcall(ns.ToggleTalentCalc)
			if _G.PlayerSpellsUtil and _G.PlayerSpellsUtil.OpenToClassTalentsTab then
				pcall(_G.PlayerSpellsUtil.OpenToClassTalentsTab)
			elseif _G.PlayerSpellsFrame then
				pcall(ShowUIPanel, _G.PlayerSpellsFrame)
			end
			r:Sleep(1)
			r:Shot("talents opened by Back to talents")
			if _G.PlayerSpellsFrame and _G.PlayerSpellsFrame:IsShown() then pcall(HideUIPanel, _G.PlayerSpellsFrame) end
			r:Sleep(0.5)
			r.charBase = CharNew(r, r.charBase, "after Back to talents opened and closed the talents window")
		end },
		{ key = "charkey2", title = "press your own character key once more, features on (your one action)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if CharacterFrame and CharacterFrame:IsShown() then
				r:WaitFor("Close the character window first.", { check = function() return not CharacterFrame:IsShown() end })
			end
			local function Count()
				local n = 0
				for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
					if type(entry.message) == "string" and entry.message:find("TextStatusBar.lua:110", 1, true) then
						n = n + (entry.count or 1)
					end
				end
				return n
			end
			local before = Count()
			r:WaitFor("Press your own character key (not the micro button, not the Menu Wheel). Then leave the window open.",
				{ check = function() return CharacterFrame and CharacterFrame:IsShown() end })
			r:Sleep(1.5)
			local errors = Count() - before
			Said110(r, "your key, features on", before)
			r:Log(("TextStatusBar.lua:110 errors from the key: %d"):format(errors))
			r.charBase = CharNew(r, r.charBase or {}, "with the character window open from your key, features on")
			r:Verdict(errors == 0, "the character key gave no secret-compare error with the Quality of life features on")
		end },
		{ key = "chartoggle", title = "the control: ToggleCharacter from our code as the reload restore does, then your key (your one action)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if CharacterFrame and CharacterFrame:IsShown() then pcall(HideUIPanel, CharacterFrame) end
			r:Sleep(0.5)
			local function Count()
				local n = 0
				for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
					if type(entry.message) == "string" and entry.message:find("TextStatusBar.lua:110", 1, true) then
						n = n + (entry.count or 1)
					end
				end
				return n
			end
			local base = CharScan() or {}
			local before = Count()
			-- (Reload.lua:18's open, and its Restore after a reload.)
			pcall(ToggleCharacter, "PaperDollFrame")
			r:Sleep(1)
			local ours = Count() - before
			Said110(r, "our ToggleCharacter (the open)", before)
			r:Log(("TextStatusBar.lua:110 errors from our own ToggleCharacter: %d"):format(ours))
			r:Shot("character window opened by our ToggleCharacter")
			r.charInfo = true
			local after = CharNew(r, base, "after our own ToggleCharacter")
			r.charInfo = nil
			local beforeClose = Count()
			pcall(HideUIPanel, CharacterFrame)
			r:Sleep(0.5)
			Said110(r, "our HideUIPanel (the close)", beforeClose)
			before = Count()
			r:WaitFor("Now press your own character key once more (the window is closed). Then leave it open.",
				{ check = function() return CharacterFrame and CharacterFrame:IsShown() end })
			r:Sleep(1.5)
			local keyErrors = Count() - before
			Said110(r, "your key (the open)", before)
			r:Log(("TextStatusBar.lua:110 errors from your key after our ToggleCharacter: %d"):format(keyErrors))
			local last = CharNew(r, after, "with the window open from your key, after our ToggleCharacter")
			-- (Not a pass or fail of ours: it is the control. Errors here = the player's error reproduced by that call.)
			r:Verdict(true, ("control, INFO: our ToggleCharacter %d error(s), your key after it %d error(s); a /reload clears it"):format(ours, keyErrors))
			if last and ours + keyErrors > 0 then r:Log("the player's error shape reproduced by a ToggleCharacter from our code") end
		end },
		-- B115's class (Tools/tests/game-window-open-taint.md): the restore opened the
		-- character window from our code and left the player's bars ours. Each other
		-- window the restore reopens, run through the restore's own opener
		-- (ns.ReloadOpenWindows), then the other places our code opens one (the
		-- Inspect window as Talent link does, the bags as the restore does), then
		-- your own character key once, after all of them.
		{ key = "winscan", title = "reopen each game window the way the reload restore does, scan, close (nothing to do)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if not (ns.ReloadOpenWindows and ns.ReloadWindows) then
				return r:Abort("Quality of Life not loaded (charload first): the restore's opener does not exist")
			end
			if not CharScan() then return r:Skip("no issecurevariable on this client") end
			if CharacterFrame and CharacterFrame:IsShown() then pcall(HideUIPanel, CharacterFrame) end
			for _, window in ipairs(ns.ReloadWindows) do
				local name = window[1]
				if not name:find("^Cinematic") then
					if InCombatLockdown() then r:Log(name .. ": in a fight, left") else
						pcall(CloseFrame(name)) -- (a toggle would close one left open)
						WinRun(r, name, { name }, function() ns.ReloadOpenWindows({ windows = { name } }) end, CloseFrame(name),
							function() WinDirect(window) end)
					end
				end
			end
		end },
		-- Run q1e62 (the first try): Friends, Encounter Journal and Group Finder exist on
		-- Forever but showed nothing after the restore's open, and said not why. Only
		-- those three, with the reason logged (the frame, its addon, a raised error) and
		-- our own direct open as a second try.
		{ key = "winwhy", title = "Friends, Encounter Journal and Group Finder again, with the reason logged (nothing to do)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if not (ns.ReloadOpenWindows and ns.ReloadWindows) then
				return r:Abort("Quality of Life not loaded (charload first): the restore's opener does not exist")
			end
			if not CharScan() then return r:Skip("no issecurevariable on this client") end
			local want = { FriendsFrame = true, EncounterJournal = true, PVEFrame = true }
			for _, window in ipairs(ns.ReloadWindows) do
				local name = window[1]
				if want[name] then
					r:Log(("%s: addon %s, loaded %s, frame is a %s before"):format(name, tostring(window.addon),
						tostring(window.addon and C_AddOns and C_AddOns.IsAddOnLoaded(window.addon)), type(_G[name])))
					pcall(CloseFrame(name))
					WinRun(r, name, { name }, function() ns.ReloadOpenWindows({ windows = { name } }) end, CloseFrame(name),
						function() WinDirect(window) end)
				end
			end
		end },
		{ key = "winother", title = "the Inspect window as Talent link opens it, and the bags as the restore does (nothing to do)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if not (ns.ReloadOpenWindows and CharScan()) then return r:Abort("Quality of Life not loaded (charload first)") end
			if _G.InspectUnit then
				WinRun(r, "InspectFrame", { "InspectFrame", "InspectPaperDollFrame" },
					function() InspectUnit("player") end, CloseFrame("InspectFrame"))
			end
			WinRun(r, "bags", { "ContainerFrameCombinedBags", "ContainerFrame1" },
				function() ns.ReloadOpenWindows({ bags = true }) end,
				function() if _G.CloseAllBags then CloseAllBags() end end)
		end },
		-- The player's bag click blocked in a fight (B140). Suspects that run the game's
		-- bag code under our taint: Shoulder Cam's talk close (CloseAllBags, then again
		-- from a hook when a bag opens), the reload restore (OpenAllBags), the Menu
		-- Wheel's Game Menu slot (CloseAllWindows). /reload first: a bag already ours
		-- before this step aborts it. Two actions: open your bags with your own key
		-- (the clean start), then one right-click on a usable bag item at the end.
		{ key = "bagclick", title = "bags: what our closes and opens leave ours, then one right-click (your 2 actions)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if not BagScan() then return r:Skip("no issecurevariable on this client") end
			r:Verdict(Control(r), "control: the scan sees a field we wrote as tainted")
			r:WaitFor("Open your bags with your own key (or the bag button) and leave them open.",
				{ check = function() return BagsShown() end })
			r:Sleep(1)
			local base = BagScan() or {}
			local baseOurs = 0
			for path, who in pairs(base) do
				if who:find("^Cinematic") then
					baseOurs = baseOurs + 1
					r:Log("    already ours before the step: " .. path .. " (by " .. who .. ")")
				end
			end
			-- (q?: ContainerFrame1-5.size were already ours at the start, after a session of
			-- tests and the reload restore's OpenAllBags: not an abort, the finding. The
			-- click is asked once at this start state, then once after our four calls.)
			r:Log(("%d bag field(s) already ours before our calls (INFO: what an earlier open from our code left)"):format(baseOurs))
			r:Log(("start: %d tainted field(s) (all the game's own or other addons'), 0 ours, bags shown %s, combat %s"):format(
				(function() local n = 0 for _ in pairs(base) do n = n + 1 end return n end)(), tostring(BagsShown()), tostring(InCombatLockdown())))
			local errsBefore = ns.DevErrorEntries and #ns.DevErrorEntries() or 0
			local function Click(label)
				local what, n = WaitBagClick(r, "Right-click one bag item that is safe to use (a potion or food), " .. label .. ". A window saying Cinematic was blocked is the answer too.")
				r:Log(("the click (%s): %s, %d bag click(s) seen"):format(label, what, n))
				r:Verdict(what == "click" and n > 0, "your right-click on a bag item (" .. label .. ") ran and was not blocked (a block here is the player's error, B140)")
			end
			if baseOurs > 0 then Click("A, now: ContainerFrame1-5 are already ours") end
			local function Scenario(label, act)
				local was = BagScan() or {}
				local ok, err = pcall(act)
				if not ok then r:Log(label .. ": the call raised " .. tostring(err)) end
				r:Sleep(0.7)
				local now = BagScan() or {}
				local fresh = {}
				for path, who in pairs(now) do
					if not was[path] then fresh[path] = who end
				end
				Report(r, fresh, label)
				r:Log(("%s: bags shown %s afterwards"):format(label, tostring(BagsShown())))
			end
			-- 1. Shoulder Cam's talk close (Camera/ShoulderCam.lua:1729).
			Scenario("1 CloseAllBags from our code (Shoulder Cam's talk close)", function() CloseAllBags() end)
			-- 2. The reload restore's open (QoL/Reload.lua), or the plain call when QoL is not loaded.
			Scenario("2 the bags opened from our code (the reload restore)", function()
				if ns.ReloadOpenWindows then
					r:Log("2: through ns.ReloadOpenWindows({ bags = true })")
					ns.ReloadOpenWindows({ bags = true })
				else
					r:Log("2: through OpenAllBags (QoL not loaded)")
					OpenAllBags()
				end
			end)
			-- 3. Shoulder Cam's hook, shutting a bag that just opened (ShoulderCam.lua:1737).
			Scenario("3 CloseAllBags again straight after an open (Shoulder Cam's hook)", function() CloseAllBags() end)
			-- 4. The Menu Wheel's Game Menu slot (QoL/MenuWheel.lua:616), with bags open.
			Scenario("4 OpenAllBags, then CloseAllWindows (Menu Wheel's Game Menu slot)", function()
				OpenAllBags()
				CloseAllWindows()
			end)
			-- Leave the bags open for the click.
			if not BagsShown() then pcall(OpenAllBags) r:Sleep(0.7) end
			local final = BagScan() or {}
			local ours = 0
			for _, who in pairs(final) do if who:find("^Cinematic") then ours = ours + 1 end end
			r:Verdict(ours == 0, ("after all four, %d bag-click field(s) written by Cinematic"):format(ours))
			local errs = ns.DevErrorEntries and #ns.DevErrorEntries() or 0
			r:Log(("dev errors before %d, after %d"):format(errsBefore, errs))
			-- The click: one right-click on a bag item, bags opened and closed by our code above.
			if baseOurs > 0 then Click("B, after our four calls too") end
			if baseOurs == 0 then Click("after our four calls") end
			pcall(CloseAllBags)
		end },
		-- q8e93 (2026-12-23): the restore's OpenAllBags left 287 item button fields ours
		-- (containerFrame, count, isExtended, itemContextMatchResult, matchesSearch,
		-- Items) and a right-click out of a fight was NOT blocked. The player's block
		-- is in a fight: the same click there, bags opened as the restore opens them.
		{ key = "bagfight", title = "bags opened as the restore does, then one right-click on a bag item IN A FIGHT (your 2 actions)", run = function(r)
			local Steps = ns.TestSteps
			if InCombatLockdown() then return r:Skip("already in a fight: start from out of one") end
			if not (ns.ReloadOpenWindows and BagScan()) then return r:Abort("Quality of Life not loaded (charload first)") end
			pcall(CloseAllBags)
			r:Sleep(0.5)
			local ok, err = pcall(ns.ReloadOpenWindows, { bags = true })
			r:Log(("the bags opened by ns.ReloadOpenWindows({ bags = true }): ok %s %s"):format(tostring(ok), ok and "" or tostring(err)))
			r:Sleep(1)
			local ours, sample = 0, {}
			for path, who in pairs(BagScan() or {}) do
				if who:find("^Cinematic") then
					ours = ours + 1
					if #sample < 6 then sample[#sample + 1] = path end
				end
			end
			r:Log(("bag fields ours now: %d (e.g. %s), bags shown %s"):format(ours, table.concat(sample, ", "), tostring(BagsShown())))
			if not BagsShown() then return r:Abort("the bags did not open") end
			if not Steps.Need(r, "fight", { ask = "Pull one mob. In the fight, right-click one bag item that is safe to use (a potion or food)." }) then
				pcall(CloseAllBags)
				return r:Skip("no fight")
			end
			local fought = InCombatLockdown()
			local what, n = WaitBagClick(r, "In the fight: right-click one bag item (a potion or food). A window saying Cinematic was blocked is the answer too.")
			r:Log(("the fight click: %s, %d bag click(s) seen, combat at the click %s (it was %s when asked)"):format(
				what, n, tostring(InCombatLockdown()), tostring(fought)))
			r:Verdict(what == "click" and n > 0, "a bag right-click in a fight, bags opened from our code the way the restore does, ran and was not blocked (a block here is B140)")
			Steps.Need(r, "outOfFight", { ask = "Finish the fight" })
			pcall(CloseAllBags)
		end },
		{ key = "winkey", title = "press your own character key once, after every window above (your one action)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			if CharacterFrame and CharacterFrame:IsShown() then
				r:WaitFor("Close the character window first.", { check = function() return not CharacterFrame:IsShown() end })
			end
			local before = Compare110()
			r:WaitFor("Press your own character key (not the micro button, not the Menu Wheel). Then leave the window open.",
				{ check = function() return CharacterFrame and CharacterFrame:IsShown() end })
			r:Sleep(1.5)
			local after = Said110(r, "your key, after every window opened from our code", before)
			r:Verdict(after - before == 0, "the character key gave no secret-compare error after the restore's windows, Inspect and bags opened from our code")
		end },
		-- (No gamepad = on/off for it: the copy is kept the same way in both.)
		{ key = "threatcvar", title = "the threat percent setting written by us (target yourself if asked)", proven = "q8c32 2026-12-12 3/3", run = function(r)
			if not (issecurevariable and TargetFrame and TargetFrame.threatNumericIndicator) then
				return r:Skip("no issecurevariable or no threat number on the target frame here")
			end
			r:Verdict(Control(r), "control: the scan sees a field we wrote as tainted")
			r:Probe("GetCVarInfo(threatShowNumeric)", C_CVar.GetCVarInfo, THREAT)
			r:Probe("IsThreatWarningEnabled()", _G.IsThreatWarningEnabled)
			ThreatCopy(r, "at the start")
			-- (The target frame reads it every half second, only with a target up.)
			if not UnitExists("target") then
				r:WaitFor("Target yourself", { check = function() return UnitExists("target") end,
					buttons = { { kind = "targetself" } } })
			end
			r:Sleep(1.5)
			ThreatCopy(r, "read by the game, a target up")
			local before = TargetFields()
			local yours = GetCVar(THREAT)
			r:Keep(THREAT, yours) -- (put back at the end, or at the next login)
			local other = yours == "1" and "0" or "1"

			-- A: just written, as any of our settings.
			SetCVar(THREAT, other)
			ThreatCopy(r, "A, right after our write")
			r:Sleep(1.5)
			local cleanA, valueA = ThreatCopy(r, "A, 1.5 s later")
			r:Verdict(cleanA ~= nil and valueA == other and UnitExists("target"), "A answered: our write leaves the game's copy "
				.. (cleanA and "CLEAN" or "OURS (tainted)"))

			-- B: the copy dropped after the write, so the game reads the setting
			-- again itself (it keeps a copy only when nothing it read was ours).
			SetCVar(THREAT, yours)
			CVarCallbackRegistry:ClearCache(THREAT)
			ThreatCopy(r, "B, right after the write and ClearCache")
			r:Sleep(1.5)
			local cleanB, valueB = ThreatCopy(r, "B, 1.5 s later")
			r:Verdict(cleanB ~= nil and UnitExists("target"), ("B answered: with ClearCache the copy is %s, %s"):format(
				cleanB and "CLEAN" or "OURS (tainted)", valueB == nil and "never kept again" or "kept again by the game"))

			local new = 0
			for key, who in pairs(TargetFields()) do
				if not before[key] then
					new = new + 1
					r:Log(("    TargetFrame.%s is now by %s"):format(key, who))
				end
			end
			r:Log(("TargetFrame: %d field(s) newly an addon's"):format(new))

			-- Where the number goes on the look you wear: a stand-in drawn over its
			-- spot (the game shows the real one only with threat).
			local main = TargetFrame.TargetFrameContent.TargetFrameContentMain
			local tab = TargetFrame.threatNumericIndicator
			for label, region in pairs({ tab = tab, strip = main.ReputationColor, name = main.Name,
				health = main.HealthBarsContainer, art = TargetFrame.TargetFrameContainer.FrameTexture,
				portrait = TargetFrame.TargetFrameContainer.Portrait }) do
				r:Probe("rect " .. label, region.GetScaledRect, region)
			end
			r:Log(("look: theme %s, shape %s, name strip %s"):format(tostring(ns.db.styleTheme), tostring(ns.db.ufShape),
				tostring(ns.db.ufNameBack)))
			local ok, left, bottom, width, height = pcall(tab.GetScaledRect, tab)
			if not (ok and left) then return r:Fail("the number's spot has no rect") end
			local scale = UIParent:GetEffectiveScale()
			local mock = CreateFrame("Frame", nil, UIParent)
			mock:SetFrameStrata("HIGH")
			mock:SetSize(width / scale, height / scale)
			mock:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left / scale, bottom / scale)
			local border = mock:CreateTexture(nil, "ARTWORK")
			border:SetAllPoints()
			border:SetTexture("Interface\\TargetingFrame\\NumericThreatBorder")
			border:SetTexCoord(0, 0.765625, 0, 0.5625)
			local text = mock:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			text:SetPoint("TOP", 0, -4)
			text:SetText("49%")
			r:Shot("a stand-in at the threat number's spot, your look", { behind = TargetFrame })
			mock:Hide()
		end },
	},
})

-- The ActionBar Auras probe (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/actionbaraurasprobe.lua < /dev/null
-- Dev/ActionBarAurasSupportTest.lua (/cine debug abasupport) from step 2 on a
-- stand-in of the addon: two holders, a slot per button, its update on a
-- target change. On both clients: the game allowing everything; the game refusing
-- the holder's alpha and the slots in a fight (the run must go to its end and
-- say so); the slots not seen as they're made (the names asked instead). How the game's real holders answer isn't known: that's what the
-- run in game is for. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local F = dofile("Tools/style-lab/frames.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function RunCase(label, client, refuse, unseen)
	print("== " .. label)
	local fight, holders = false, {}
	local function Holder(unit)
		local slots = {}
		local h = { _alpha = 1, slots = slots }
		local function Guard() if refuse and fight then error("refused in a fight", 0) end end
		h.GetObjectType = function() return "AuraContainer" end
		h.GetParent = function() return nil end
		h.GetName = function() return nil end
		h.GetUnit = function() return unit end
		h.IsForbidden = function() return false end
		h.IsVisible = function() return true end
		h.IsProtected = function() return false end
		h.GetEffectiveScale = function() return 1 end
		h.SetAlpha = function(self, a) Guard() self._alpha = a end
		h.GetAlpha = function(self) return self._alpha end
		h.GetEffectiveAlpha = h.GetAlpha
		h.AddAuraSlot = function(_, key) slots[key] = { on = false } end
		h.IsAuraSlotEnabled = function(_, key) return slots[key] and slots[key].on end
		h.SetAuraSlotEnabled = function(_, key, on) Guard() slots[key].on = on end
		h.SetAuraSlotFilterString = function(_, key, s) slots[key].filter = s end
		h.SetAuraSlotCandidateFilters = function(_, key, t) slots[key].want = t end
		h.GetAuraSlotFrame = function(_, key) return nil end
		holders[#holders + 1] = h
		return h
	end
	local player, target = Holder("player"), Holder("target")
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
		F.Install(w)
		w.Methods.IsIgnoringParentAlpha = function() return false end
		UnitAffectingCombat, MouseIsOver = function() return fight end, function() return false end
		UnitIsDeadOrGhost, UnitIsDead, UnitIsGhost = function() return false end, function() return false end, function() return false end
		GetMouseFoci, UnitExists = function() return {} end, function() return false end
		IsMouseButtonDown, ChatEdit_GetActiveWindow = function() return false end, function() return nil end
		C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end }, { __index = function() return function() end end })
		GetUIPanel = GetUIPanel or function() return nil end
		for i, name in ipairs({ "MainMenuBar", "MultiBarBottomLeft" }) do
			local bar = CreateFrame("Frame", name, UIParent)
			bar:SetSize(540, 44)
			bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 12 + 48 * i)
			bar.CinematicDrift = false
			local button = CreateFrame("Button", i == 1 and "ActionButton1" or "MultiBarBottomLeftButton1", bar)
			button:SetSize(40, 40)
			button:SetPoint("LEFT", bar, "LEFT", 2, 0)
		end
		CinematicDB = { abaSupportTap = true, abaSupportSolo = nil }
		rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "ActionBarAuras" end)
		hooksecurefunc = function(t, name, fn)
			if type(t) ~= "table" then return end
			local was = t[name]
			if type(was) ~= "function" or (unseen and name == "AddAuraSlot") then return end
			t[name] = function(...)
				local a, b, c = was(...)
				fn(...)
				return a, b, c
			end
		end
		issecurevariable = function() return false, "ActionBarAuras" end
		EnumerateFrames = function(after)
			if not after then return holders[1] end
			for i, h in ipairs(holders) do if h == after then return holders[i + 1] end end
		end
	end)
	local now, timers, tickers, fades = 100, {}, {}, nil
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.05
			if fades then fades(0.05) end
			local due = {}
			for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
			for i = #due, 1, -1 do due[i].fn() end
			for _, t in ipairs(tickers) do
				if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
			end
		end
	end
	InCombatLockdown = function() return fight end
	Screenshot = function() end
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	ns.AddonUp = function() return true end
	C_UnitAuras.GetAuraDataByIndex = function()
		if fight and client == "forever" then error("Auras cannot be accessed when secret", 0) end
		return { name = "a buff" }
	end
	-- CineMode's fades, real (Frames.lua), on two bars with a button each.
	local cine = false
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	ns.MarkChatHolders, ns.IsChatActive = function() end, function() return false end
	ns.EditModeActive, ns.ChatCamImmersive = function() return false end, function() return false end
	rawset(_G, "ChatFrame1", nil)
	Minimap.GetZoom, Minimap.SetZoom, Minimap.GetZoomLevels = function() return 0 end, function() end, function() return 3 end
	for _, key in ipairs(ns.HANDLE_SWITCHES) do ns.db[key] = true end
	ns.db.cineShow = ns.db.cineShow or {}
	ns.db.cineShow.mainbar, ns.db.cineShow.bottomleft = false, true -- (one up in CineMode, one not)
	ns.db.hiddenAlpha = 0
	ns.BumpSettings()
	ns.BuildManagedList()
	fades = function(elapsed) ns.UpdateFrames(cine, elapsed) end
	local buttons = { "ActionButton1", "MultiBarBottomLeftButton1" }
	-- (The addon's own start at PLAYER_LOGIN, after our tap.)
	local function AddonUpdate()
		for _, h in ipairs(holders) do
			for _, key in ipairs(buttons) do pcall(h.SetAuraSlotEnabled, h, key, h == player) end
		end
	end
	for _, h in ipairs(holders) do for _, key in ipairs(buttons) do h:AddAuraSlot(key) end end
	AddonUpdate()

	ns.HandleSlash("debug abasupport found hidden together cine calm cost fight follow after back")
	local pulled
	for _ = 1, 3000 do
		Advance(0.1)
		local run = ns.TestKit.Running()
		if not run then break end
		if run.step and run.step.key == "fight" and run.waiting and not pulled then
			pulled = true
			wow.Fire("PLAYER_TARGET_CHANGED")
			AddonUpdate()
			Advance(0.3)
			Check("lit again before the fight", player.slots[buttons[1]].filter == "HELPFUL")
			AddonUpdate()
			Check("B held off through the addon's own update", player.slots[buttons[2]].on == false)
			fight = true
			wow.Fire("PLAYER_REGEN_DISABLED")
		elseif run.step and run.step.key == "follow" and run.waiting and not fight
			and tostring(run.asked):find("^Target") then
			wow.Fire("PLAYER_TARGET_CHANGED")
			AddonUpdate()
			fight = true
			wow.Fire("PLAYER_REGEN_DISABLED")
		elseif run.step and run.step.key == "follow" and fight and run.waiting and tostring(run.asked):find("Done fighting") then
			fight = false
		elseif run.step and run.step.key == "after" and fight then
			fight = false
		end
	end
	local log = CinematicDB.abaSupportTestLog or {}
	local function Has(text)
		for _, line in ipairs(log) do if line:find(text, 1, true) then return line end end
	end
	if fails > 0 or (arg and arg[1] == "log") then for _, line in ipairs(log) do print("   " .. line) end end
	Check("ran to its end", Has("DONE: "), Has("DONE: ") or "no DONE line")
	Check("no Lua error in the test", not Has("Lua error"))
	Check("two holders found at load", Has("PASS found: two holders found"))
	Check(unseen and "names not seen: said so, and asked one by one" or "buttons' names seen as slots are made",
		unseen and Has("FAIL found: holder 1: every slot's key") and Has("asked one by one: 2")
			or not unseen and Has("PASS found: holder 1: every slot's key"))
	Check("the addon's update goes through ours", Has("PASS fight: fight: the addon's own updates"))
	Check("calm alpha passes", Has("PASS calm: calm: the holder takes our alpha"))
	Check("fight alpha " .. (refuse and "fails" or "passes"),
		Has((refuse and "FAIL" or "PASS") .. " fight: fight: the holder takes our alpha"))
	Check("fight slot " .. (refuse and "fails" or "passes"),
		Has((refuse and "FAIL" or "PASS") .. " fight: fight: one square's slot"))
	for _, want in ipairs({ "two bars hidden: square A off", "two bars hidden: square B off", "back: square A on",
		"every bar hidden: the player holder at 0", "CineMode: square A off", "CineMode: square B on", "CineMode off: square A on" }) do
		Check("the support: " .. want, Has("PASS ") and (function()
			for _, line in ipairs(log) do if line:find("verdict PASS", 1, true) and line:find(want, 1, true) then return true end end
		end)())
	end
	if not refuse then
		Check("the support in a fight", Has("fight, two bars hidden: square A off") and Has("PASS follow: fight, bars back: square A on")
			and Has("PASS follow: fight: every bar hidden, the holder at 0"))
		Check("no FAIL line", unseen or not Has("verdict FAIL"), Has("verdict FAIL"))
	end
	Check("holders back at 1", player._alpha == 1 and target._alpha == 1, player._alpha)
	Check("nothing forced left", next(ns.db.frameForce) == nil)
	Check("the load flag is gone", CinematicDB.abaSupportTap == nil)
end
RunCase("all allowed, retail", "retail")
RunCase("all allowed, Forever", "forever")
RunCase("refused in a fight", "forever", true)
RunCase("slots not seen as they are made", "forever", false, true)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop

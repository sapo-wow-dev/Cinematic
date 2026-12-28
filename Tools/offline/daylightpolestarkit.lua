-- /cine debug daylightpolestar (Dev/DaylightPolestarSupportTest.lua) rehearsed on a stand-in plugin, with pretend
-- time: the test's own logic, not the game's fading.
--   python -I Tools/offline/run.py Tools/offline/daylightpolestarkit.lua < /dev/null
-- Once as it should be (no FAIL in its log, everything put back), then with DaylightUI's fade winning over ours and
-- with the tab not standing in for the box: each must FAIL.
-- luacheck: push ignore 111 112 113 121 122 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Run(broken)
	local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
	rawset(_G, "UIPanelWindows", {})
	local now, timers, tickers = 100, {}, {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	Screenshot = function() end
	InCombatLockdown = function() return false end
	local cine = false
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end

	-- The stand-in plugin.
	local function Frame(name, parent)
		local f = CreateFrame("Frame", name, parent)
		local alpha, up, shown = 1, parent, true
		rawset(f, "GetAlpha", function() return alpha end)
		rawset(f, "SetAlpha", function(_, a) alpha = a end)
		rawset(f, "GetParent", function() return up end)
		rawset(f, "SetParent", function(_, p) up = p end)
		rawset(f, "SetShown", function(_, s) shown = s end)
		rawset(f, "Show", function() shown = true end)
		rawset(f, "Hide", function() shown = false end)
		rawset(f, "IsShown", function() return shown end)
		rawset(f, "IsVisible", function() return shown and (up == UIParent or up:IsVisible()) end)
		rawset(f, "GetEffectiveAlpha", function() return alpha * (up == UIParent and 1 or up:GetEffectiveAlpha()) end)
		rawset(f, "GetFrameStrata", function() return "LOW" end)
		rawset(f, "IsIgnoringParentAlpha", function() return false end)
		rawset(f, "GetName", function() return name end)
		if name then rawset(_G, name, f) end
		return f
	end
	local box = Frame("DaylightPolestarGuide", UIParent)
	local body = Frame(nil, box)
	local guide = Frame("PolestarGuideFrame", body)
	local tab = Frame(nil, UIParent)
	rawset(tab, "GetObjectType", function() return "Button" end)
	rawset(tab, "GetSize", function() return 17, 34 end)
	tab.icon = {}
	rawset(UIParent, "GetChildren", function() return box, tab end)
	local set = { show = true, flyout = true }
	local wrote = false -- (DaylightUI:Set marks a character set up: never called.)
	local ownFade = { mode = "never", alpha = 0.5 }
	DaylightUI = {
		GetModule = function(_, name) return { enabled = true, db = name == "Quests" and { fade = ownFade } or set } end,
		Set = function() wrote = true end,
		Fade = { State = function() return 1, 1 end },
	}
	local tabs, asked = {}, 0
	local function Redraw() -- (its 0.2 s round)
		local there = set.show and #tabs > 0
		box:SetShown(there)
		tab:SetShown(there)
		guide:SetParent(set.show and body or UIParent)
	end
	local dock = nil
	Polestar = {
		Engine = {
			TabLiveSteps = function() return tabs end,
			TabIds = function() return tabs[1] and { "g" } or {} end,
			StartGuide = function() -- (its guides come in late: nothing for the first 3 asks, or ever without them)
				asked = asked + 1
				if asked > 3 and broken ~= "guides" then tabs[1] = { guide = { id = "g" } } return 1 end
			end,
			CloseTab = function() tabs[1] = nil end,
		},
		Get = function(path) if path == "qol.buttonDock" then return dock or false end return true end,
		GetStored = function(path) if path == "qol.buttonDock" then return dock end end,
		Set = function(path, value) if path == "qol.buttonDock" then dock = value end end,
	}
	local up = { DaylightPolestar = true, DaylightUI = true, DaylightUI_Quests = true, Polestar = true, Polestar_Guides = true }
	C_AddOns.GetAddOnEnableState = function() return 2 end
	local isLoaded, addonUp, onLoaded = C_AddOns.IsAddOnLoaded, ns.AddonUp, ns.AddOnLoaded
	C_AddOns.IsAddOnLoaded = function(name) if up[name] then return true, true end return isLoaded(name) end
	ns.AddonUp = function(name) return up[name] or addonUp(name) end
	ns.AddOnLoaded = function(name) return up[name] or onLoaded(name) end
	C_AddOns.DoesAddOnExist = function() return true end
	ns.db.handleFrames, ns.db.handleAddonFrames = true, true
	wow.Fire("ADDON_LOADED", "CinematicDev")
	wow.Fire("ADDON_LOADED", "Cinematic")
	for name in pairs(up) do wow.Fire("ADDON_LOADED", name) end
	ns.BuildManagedList()
	if broken == "tab" then ns.hoverStandIn[tab] = nil end

	-- (The fade itself, as simple as it goes: the row's force, else CineMode, else the mouse.)
	local mouse, ownWas = false, "never"
	rawset(tab, "IsMouseOver", function() return mouse end)
	rawset(guide, "IsMouseOver", function() return false end)
	local function Fade()
		local force = ns.db.frameForce and ns.db.frameForce["addon:plsGuide"]
		local want = force == "hide" and 0 or force == "show" and 1 or (cine and not (mouse and ns.hoverStandIn[tab] == box)) and 0 or 1
		if broken == "fade" and force == "hide" and math.floor(now * 10) % 7 == 0 then want = 0.6 end
		if ownFade.mode ~= ownWas and broken ~= "idle" then -- (its fade moves: writes of its own, ours on top)
			ownWas = ownFade.mode
			for _ = 1, 4 do box:SetAlpha(want) end
		end
		if box:GetAlpha() ~= want then box:SetAlpha(want) end
		guide:SetAlpha(guide:GetParent() == UIParent and want or 1)
		tab:SetAlpha(want)
	end
	ns.RefreshFrameForce = Fade
	local stepAt
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			Redraw()
			Fade()
			local due = {}
			for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
			for i = #due, 1, -1 do due[i].fn() end
			for _, t in ipairs(tickers) do
				if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
			end
			-- (The player: the mouse on the mark 2 s after CineMode has it hidden.)
			if cine and box:GetAlpha() == 0 then stepAt = stepAt or now end
			if stepAt and now - stepAt > 8 then mouse = true end
			if not cine then stepAt, mouse = nil, false end
		end
	end
	hooksecurefunc = function(object, method, fn) -- (load.lua's does nothing: the test counts writes with it)
		if type(object) ~= "table" then return end
		local was = object[method]
		rawset(object, method, function(...) was(...) fn(...) end)
	end
	local forceWas = ns.db.frameForce and ns.db.frameForce["addon:plsGuide"]
	ns.HandleSlash("debug daylightpolestar full")
	Advance(260)
	local log = CinematicDB.daylightPolestarSupportTestLog or ns.db.daylightPolestarSupportTestLog or {}
	local pass, bad = 0, {}
	for _, line in ipairs(log) do
		if line:find("PASS", 1, true) and not line:find("pass=", 1, true) then pass = pass + 1 end
		if line:find("FAIL", 1, true) and not line:find("FAIL 0", 1, true) then bad[#bad + 1] = line end
	end
	local backed = set.show == true and dock == nil and #tabs == 0 and not wrote and ownFade.mode == "never" and ownFade.alpha == 0.5 and (ns.db.frameForce or {})["addon:plsGuide"] == forceWas and not cine
	return pass, bad, backed, log
end

local pass, bad, backed, log = Run()
Check("as it should be: every step judged", pass >= 20, pass .. " passes")
Check("as it should be: nothing fails", #bad == 0, bad[1])
Check("as it should be: put back", backed)
if #bad > 0 or pass < 20 then for _, line in ipairs(log) do print("    " .. line) end end
_, bad = Run("fade")
Check("the box coming back by itself: caught", #bad > 0 and table.concat(bad):find("stays hidden", 1, true), bad[1])
_, bad = Run("tab")
Check("the tab not standing in: caught", #bad > 0, bad[1])
_, bad = Run("idle")
Check("DaylightUI's fade never moving: caught", table.concat(bad):find("did write the box", 1, true) ~= nil, bad[1])
local none, _, _, said = Run("guides")
Check("no guides installed: stops to ask, judges nothing", none == 0 and table.concat(said):find("no guide open in Polestar", 1, true) ~= nil)
print(fails == 0 and "PASS all" or ("FAIL " .. fails))
-- luacheck: pop

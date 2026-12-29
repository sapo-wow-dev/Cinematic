-- /cine debug flaresync: FlareUI's writes to the game's frames followed as it makes them
-- (Support/FlareUI.lua, FollowWrites), not looked for every frame. Ledger Tools/tests/flaresync.md,
-- fix card Tools/audits/2026-12-28-flareui-own-alpha-on-its-fades.md.
-- FlareUI alone with Cinematic. Its own fades are set for the run (in memory only: put back at the
-- end, and at any logout or reload before its settings are saved). Steps:
--   1 solo   every other addon off, FlareUI on (a Reload)
--   2 setup  its fader reached, its frames fading by a rule, which of them we follow
--   3 probe  a frame held by a looping animation (its Gamepad UI chat): does GetAlpha say so?
--   4 fades  CineMode on, FlareUI fading them out and in: no frame drawn at another alpha than ours,
--            its fade ends while we hide them
--   5 level  Opacity while hidden 30%: they sit at it, and come back full (a shot)
--   6 cost   20 s old way, 20 s new, twice: with its fades set, then with FlareUI as you have it
--   7 back   your addons back (a Reload)
-- Into CinematicDB.flareSyncTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local KEYS = { "bar1", "bar2", "bar3", "bags", "menu", "minimap", "chat", "cdm_essential", "cdm_utility", "cdm_buffs" }
local putBack -- what FlareUI had: { elements = { key -> table or false }, module = the switch }

local function Flare()
	local flare = _G.FlareUI
	return type(flare) == "table" and flare.db and type(flare.db.profile) == "table" and flare or nil
end
local function SetFades()
	local flare = Flare()
	local vis = flare and flare.db.profile.visibility
	if not (vis and type(vis.elements) == "table") then return false end
	putBack = putBack or {}
	if not putBack.elements then
		putBack.elements = {}
		for _, key in ipairs(KEYS) do putBack.elements[key] = rawget(vis.elements, key) or false end
	end
	for _, key in ipairs(KEYS) do
		vis.elements[key] = { show = "nocombat", group = 0, fadeIn = "slow", fadeOut = "slow", minAlpha = 0, fadeDelay = 0 }
	end
	flare.Visibility:Refresh()
	return true
end
local function FadesBack(quiet)
	local flare = Flare()
	if not (flare and putBack and putBack.elements) then return false end
	flare.Visibility.inFight = nil
	for key, was in pairs(putBack.elements) do flare.db.profile.visibility.elements[key] = was or nil end
	putBack.elements = nil
	if not quiet then flare.Visibility:Refresh() end
	return true
end

-- Its Cooldown Manager page is read once, as its modules start: on for this login only, and only while
-- the test asks. (Our file loads before FlareUI, so this runs before its own PLAYER_LOGIN.)
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:RegisterEvent("PLAYER_LOGOUT")
login:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGOUT" then
		FadesBack(true)
		if putBack and putBack.module then
			local flare = Flare()
			if flare then flare.db.profile.cooldownmanager.enabled = putBack.module.was end
		end
		return
	end
	if not CinematicDB or not CinematicDB.flareSyncTestLogin then return end
	CinematicDB.flareSyncTestLogin = nil
	local flare = Flare()
	local cdm = flare and flare.db.profile.cooldownmanager
	if type(cdm) == "table" and not cdm.enabled then
		putBack = putBack or {}
		putBack.module = { was = cdm.enabled }
		cdm.enabled = true
	end
end)

-- What it can fade now, with our entry for each: { name, frame, entry }.
local function Followed()
	local fader = ns.FlareSyncState and ns.FlareSyncState()
	local list, seen = {}, {}
	local entries = {}
	for _, entry in ipairs(ns.managed or {}) do if entry.ownAlpha then entries[entry.frame] = entry end end
	local function Add(frame, name)
		if type(frame) ~= "table" or seen[frame] or not entries[frame] then return end
		seen[frame] = true
		list[#list + 1] = { name = name, frame = frame, entry = entries[frame] }
	end
	for _, members in pairs(fader and fader.groups or {}) do
		for _, data in ipairs(members) do
			Add(data.frame, tostring(data.key) .. "=" .. tostring(data.frame and data.frame.GetName and data.frame:GetName()))
		end
	end
	for i = 1, 10 do Add(_G["ChatFrame" .. i], "ChatFrame" .. i) end
	return list, fader
end

-- Every frame: is each of them at the alpha we last gave it? One that isn't was drawn at FlareUI's.
local watcher = CreateFrame("Frame")
watcher:Hide()
local seen
watcher:SetScript("OnUpdate", function()
	if not seen then return end
	seen.frames = seen.frames + 1
	if seen.fader.fading then seen.fading = seen.fading + 1 end
	for _, each in ipairs(seen.list) do
		local gap = Steps.Gap(each.frame:GetAlpha(), each.entry.applied)
		if gap == nil then seen.unreadable = seen.unreadable + 1
		elseif math.abs(gap) > 0.02 then
			seen.flashes = seen.flashes + 1
			seen.by[each.name] = math.max(seen.by[each.name] or 0, math.abs(gap))
		end
	end
end)
local function Watch(list, fader)
	seen = { list = list, fader = fader, frames = 0, fading = 0, flashes = 0, unreadable = 0, by = {} }
	watcher:Show()
end
local function Watched(r, label)
	watcher:Hide()
	local got = seen
	seen = nil
	local names = {}
	for name, gap in pairs(got.by) do names[#names + 1] = ("%s %.2f"):format(name, gap) end
	table.sort(names)
	r:Log(("%s: %d frames, FlareUI mid-fade on %d, %d reads off ours, %d unreadable%s"):format(label, got.frames, got.fading,
		got.flashes, got.unreadable, #names > 0 and ": " .. table.concat(names, ", ") or ""))
	return got
end
-- FlareUI told it's in a fight, or not: its rule "out of combat" hides them, or shows them.
local function Fight(on)
	local visibility = Flare().Visibility
	visibility.inFight = on or nil
	visibility.MarkAllDirty()
end

local function Cost(r, label)
	r:Sleep(2)
	if not ns.StartProfile(20, true, false) then r:Fail("the profiler would not start") return nil end
	r:WaitFor(nil, { handsOff = true, check = function() return not ns.IsProfiling() end })
	local summary = ns.lastProfile
	r:Log(("%s: Cinematic %.4f ms a frame, %.1f fps, %.1f s"):format(label, summary.total, summary.fps, summary.seconds))
	local rows = {}
	for _, row in ipairs(summary.sections or {}) do rows[#rows + 1] = row end
	table.sort(rows, function(a, b) return a.ms > b.ms end)
	for i = 1, math.min(6, #rows) do
		r:Log(("%s: %s %.4f ms a frame, %.2f calls a frame"):format(label, rows[i].name, rows[i].ms, rows[i].calls))
	end
	return summary.total * 1000
end

ns.TestKit.Define({
	name = "flaresync",
	key = "flareSyncTest",
	title = "FlareUI: only its fades followed",
	about = "FlareUI alone: no flash as it fades bars, chat and cooldowns under CineMode, and what Cinematic costs, old way and new",
	needs = "WoW Forever, FlareUI installed, gamepad UI off, out of a fight, standing still",
	gamepad = false,
	cineMode = true,
	settings = { "handleFrames", "cineShow", "hiddenAlpha" },
	files = { "Support/FlareUI.lua", "Frames.lua", "Core.lua" },
	context = function()
		local fader, watching, pads = nil, nil, nil
		if ns.FlareSyncState then fader, watching, pads = ns.FlareSyncState() end
		return ("FlareUI up: %s, its fader reached: %s, watched every frame: %s, gamepad chat windows: %s, syncEveryFrame: %s"):format(
			tostring(ns.AddonUp("FlareUI")), tostring(fader ~= nil), tostring(watching), tostring(pads), tostring(ns.syncEveryFrame))
	end,
	putBack = function()
		watcher:Hide()
		seen = nil
		return FadesBack() and "FlareUI's own fades as they were" or nil
	end,
	steps = {
		{ key = "solo", title = "FlareUI alone with Cinematic", gameOnly = "the addon list and a Reload", run = function(r)
			if type(CinematicDB.soloAddons) == "table" then ns.SoloAddons("off", true) end
			ns.SoloAddons("FlareUI", true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("FlareUI isn't installed on this client") end
			CinematicDB.flareSyncTestSolo = true
			CinematicDB.flareSyncTestLogin = true
			r:Log("solo for FlareUI: " .. table.concat(CinematicDB.soloAddons.keep or {}, ", "))
			r:WaitFor("Reload, for FlareUI alone with Cinematic",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "setup", title = "its fader reached, its fades set", gameOnly = "FlareUI's own code", run = function(r)
			r:Log("addons loaded: " .. table.concat(Steps.LoadedAddons(), ", "))
			if not (ns.AddonUp("FlareUI") and Flare()) then return r:Abort("FlareUI isn't loaded") end
			r:Require(ns.FlareSyncState ~= nil and not ns.syncEveryFrame, "FlareUI's writes are followed, no every-frame check")
			r:Require(SetFades(), "FlareUI's fades set for the run")
			r:Sleep(1)
			local list = Followed()
			local names, bars, chat, cooldowns = {}, false, false, false
			for _, each in ipairs(list) do
				names[#names + 1] = each.name
				bars = bars or each.name:find("^bar%d") ~= nil
				chat = chat or each.name:find("^ChatFrame") ~= nil
				cooldowns = cooldowns or each.name:find("^cdm_") ~= nil
			end
			r:Log(("%d of its frames followed by us: %s"):format(#list, table.concat(names, ", ")))
			r:Verdict(bars, "an action bar is among them")
			r:Verdict(chat, "a chat window is among them")
			r:Verdict(cooldowns, "a cooldown viewer is among them")
		end },
		{ key = "probe", proven = "flaresync run 1 (q7f54): GetAlpha reads the animated alpha", title = "alpha under a looping animation", gameOnly = "the game's animations", run = function(r)
			local frame = CreateFrame("Frame", nil, UIParent)
			frame:SetSize(1, 1)
			frame:SetPoint("BOTTOMLEFT")
			local group = CreateFrame("Frame"):CreateAnimationGroup()
			local anim = group:CreateAnimation("Alpha")
			anim:SetTarget(frame)
			anim:SetDuration(3600)
			anim:SetFromAlpha(0.4)
			anim:SetToAlpha(0.4)
			group:SetLooping("REPEAT")
			group:Play()
			r:Sleep(0.5)
			r:Probe("GetAlpha, animation holding 0.4", frame.GetAlpha, frame)
			frame:SetAlpha(0.1)
			r:Probe("GetAlpha right after SetAlpha(0.1)", frame.GetAlpha, frame)
			r:Sleep(0.3)
			r:Probe("GetAlpha 0.3 s later", frame.GetAlpha, frame)
			group:Stop()
			r:Probe("GetAlpha, animation stopped", frame.GetAlpha, frame)
			frame:Hide()
		end },
		{ key = "fades", proven = "flaresync run 1 (q7f54): no flash in 629 frames, full after", title = "its fades under CineMode", seconds = 25, gameOnly = "FlareUI's own fader", run = function(r)
			if not (Flare() and putBack and putBack.elements) then return r:Fail("its fades aren't set: run setup too") end
			r:Set("handleFrames", true)
			r:Set("cineShow", {})
			r:Prompt("Hands off.", "FlareUI's fades, with CineMode on. Keep the mouse off the bars and the chat.", nil, nil, true)
			if not Steps.Cine(r, true) then return end
			local list, fader = Followed()
			local held = 0
			for _, each in ipairs(list) do if (Steps.Num(each.entry.applied) or 1) < 0.05 then held = held + 1 end end
			r:Verdict(held > 0, ("CineMode hides %d of the %d"):format(held, #list))
			r:Sleep(1)
			Watch(list, fader)
			r:Sleep(3)
			local rest = Watched(r, "FlareUI wants them shown, we hide them")
			r:Verdict(rest.fading < rest.frames * 0.1, "its fade ends while we hide them")
			Watch(list, fader)
			for _ = 1, 3 do
				Fight(true)
				r:Sleep(1.3)
				Fight(false)
				r:Sleep(1.3)
			end
			local got = Watched(r, "out and in three times, CineMode on")
			r:Verdict(got.flashes == 0, "no frame drawn at FlareUI's alpha over ours")
			if not Steps.Cine(r, false) then return end
			Watch(list, fader)
			Fight(true)
			r:Sleep(1.3)
			Fight(false)
			r:Sleep(1.3)
			got = Watched(r, "out and in, CineMode off")
			r:Verdict(got.fading > 0, "its own fades play with CineMode off")
			local low = {}
			for _, each in ipairs(list) do
				local alpha = Steps.Num(each.frame:GetAlpha())
				if alpha and alpha < 0.95 then low[#low + 1] = ("%s %.2f"):format(each.name, alpha) end
			end
			r:Verdict(#low == 0, "all back to full after" .. (#low > 0 and ": " .. table.concat(low, ", ") or ""))
		end },
		{ key = "level", proven = "flaresync run 1 (q7f54): 18 at 30%, the shot", title = "Opacity while hidden 30%", seconds = 15, gameOnly = "FlareUI's own fader", run = function(r)
			if not (Flare() and putBack and putBack.elements) then return r:Fail("its fades aren't set: run setup too") end
			r:Set("handleFrames", true)
			r:Set("cineShow", {})
			r:Set("hiddenAlpha", 0.3)
			r:Prompt("Hands off.", "Opacity while hidden 30%.", nil, nil, true)
			if not Steps.Cine(r, true) then return end
			r:Sleep(1)
			local list = Followed()
			local wrong, at = {}, 0
			for _, each in ipairs(list) do
				local floor = Steps.Num(each.entry.hiddenFloor)
				if floor and (Steps.Num(each.entry.alpha) or 1) < 0.05 then
					local alpha = Steps.Num(each.frame:GetAlpha())
					if alpha and math.abs(alpha - floor) < 0.03 then at = at + 1
					else wrong[#wrong + 1] = ("%s %s, FlareUI's %s"):format(each.name, Steps.Show(alpha), Steps.Show(each.entry.baseAlpha)) end
				else
					r:Log(("not judged, not at its hidden level: %s"):format(each.name))
				end
			end
			r:Verdict(at > 0 and #wrong == 0, ("%d at 30%%%s"):format(at, #wrong > 0 and "; not: " .. table.concat(wrong, ", ") or ""))
			r:Shot("held at 30%")
			r:Set("hiddenAlpha", 0)
			Steps.Cine(r, false)
		end },
		{ key = "cost", proven = "flaresync run 1 (q7f54): 57% and 52% less", title = "what Cinematic costs, old way and new", seconds = 110, gameOnly = "the profiler's clock", run = function(r)
			if not Flare() then return r:Fail("FlareUI isn't loaded") end
			if ns.IsProfiling() then return r:Fail("a recording is already running: stop it and run this again") end
			r:Set("handleFrames", true)
			if not Steps.Cine(r, true) then return end
			r:Prompt("Hands off.", "Recording 20 s, four times: stand still, mouse still.", nil, nil, true)
			if putBack and putBack.elements then
				Steps.AB(r, { flag = "flareSync", what = "with its fades set (microseconds a frame): the new way costs less",
					measure = function(label) return Cost(r, "fades set, " .. (label == "off" and "old" or "new")) end })
			end
			FadesBack()
			Steps.AB(r, { flag = "flareSync", what = "FlareUI as you have it (microseconds a frame): the new way costs less",
				measure = function(label) return Cost(r, "as yours, " .. (label == "off" and "old" or "new")) end })
			Steps.Cine(r, false)
		end },
		{ key = "back", title = "your addon list back", gameOnly = "the addon list and a Reload", run = function(r)
			FadesBack()
			if not CinematicDB.flareSyncTestSolo then r:Log("no solo step in this run: list left as it was") return end
			CinematicDB.flareSyncTestSolo = nil
			ns.SoloAddons("off", true)
			r:Log("addon list put back")
			r:WaitFor("Reload, to get your addons back",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "done", title = "done", run = function(r)
			r:Log("addons now: " .. (ns.AddonUp("FlareUI") and "FlareUI still loaded" or "your list"))
		end },
	},
})

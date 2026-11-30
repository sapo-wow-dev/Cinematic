-- /cine debug spokentest: one run recording Spoken's narrator windows and
-- their portraits, after a player saw the speaker's head stay on screen with
-- the window faded (the portrait is a 3D model, which doesn't fade with its
-- window: Support/Spoken.lua makes it follow), and then "something is
-- hiding it". Spoken is set to its Large Window (the style with a 3D model)
-- for the run, and put back. The log gets each window and its portrait
-- whenever they change (shown, alpha, effective alpha, Cinematic's fade of
-- it, which portrait kind shows), every SetAlpha / Show / Hide on them with
-- its caller, Cinematic's reasons (/cine why) as each step starts and as a
-- window shows, and the problems: HEAD LEFT (the portrait clearly above its
-- window) and PORTRAIT HIDDEN (the window up, its portrait not).
-- Screenshots 5, 12 and 20 sec into each step and as a window shows.
-- A kit test (Dev/TestKit.lua), two timed steps, each with a quest giver
-- talked to so Spoken reads (the test turns CineMode, and puts it back):
--   1 off  CineMode off for 30 s: PASS when no HEAD LEFT / PORTRAIT HIDDEN
--   2 on   CineMode on for 30 s: the same
-- Into CinematicDB.spokenTestLog (the kit's). Dev copy only (CinematicDev.toc).
local ADDON_NAME, ns = ...

local STEP_TIME = 30
local WINDOWS = { "SpokenPlayerFrame", "SpokenMinimalPlayerFrame", "SpokenSubtitleFrame" }
local SHORT = { SpokenPlayerFrame = "narrator", SpokenMinimalPlayerFrame = "minimal", SpokenSubtitleFrame = "subtitles" }

local run -- { r, step, last, hooked, wasVisible, bad, badSince, badSeen, ticker }

local function Num(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end

local function Log(text)
	if run then run.r:Log(text) end
end

-- (Wrapped: C_Timer refused the game's Screenshot itself on WoW Forever.)
local function Shot(why)
	Log(("screenshot: %s at %s"):format(why, date("%m%d%y_%H%M%S")))
	pcall(Screenshot)
end

local function Call(object, method)
	if not (object and object[method]) then return nil end
	local ok, value = pcall(object[method], object)
	return ok and value or nil
end

-- Who called: the stack's first lines past this file, paths cut short.
local function Caller()
	local stack = debugstack(3, 6, 0) or ""
	local out = {}
	for line in stack:gmatch("[^\n]+") do
		if not line:find("SpokenTest") then
			line = line:gsub("Interface[/\\]AddOns[/\\]", ""):gsub("%[string \"@?", ""):gsub("\"%]", "")
			out[#out + 1] = line:sub(1, 90)
			if #out >= 3 then break end
		end
	end
	return table.concat(out, " < ")
end

local function ModelOf(name, window)
	if name == "SpokenSubtitleFrame" then
		local env = rawget(_G, "SpokenEnv")
		local subtitle = type(env) == "table" and rawget(env, "Subtitle")
		local viewport = type(subtitle) == "table" and subtitle.viewport
		return viewport and viewport.model, viewport
	end
	local portrait = window.portrait
	if not portrait then return nil end
	if name == "SpokenMinimalPlayerFrame" then
		return portrait.viewport and portrait.viewport.model, portrait.viewport
	end
	return portrait.model, portrait
end

local function EntryOf(window)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == window then return entry end
	end
end

-- A region's state, short.
local function State(region)
	if not region then return "none" end
	return ("shown %s visible %s alpha %s effective %s"):format(tostring(Call(region, "IsShown")),
		tostring(Call(region, "IsVisible")), Num(Call(region, "GetAlpha")), Num(Call(region, "GetEffectiveAlpha")))
end

local function Spoken()
	local spoken = rawget(_G, "Spoken")
	local playing
	if spoken and spoken.GetNowPlaying then
		local ok, now = pcall(spoken.GetNowPlaying, spoken)
		playing = ok and now ~= nil
	end
	local style, hidePortrait = "?", "?"
	local env = rawget(_G, "SpokenEnv")
	local addon = type(env) == "table" and rawget(env, "Addon")
	if addon and addon.Profile then
		local ok, frame = pcall(addon.Profile, addon, "Frame")
		if ok and type(frame) == "table" then
			hidePortrait = tostring(frame.HidePortrait)
			style = tostring(frame.Style or frame.PlayerStyle or frame.Mode)
		end
	end
	return playing, style, hidePortrait
end

-- Spoken's window style (Large Window "classic" is the one with a 3D model).
local function SpokenFrameConfig()
	local env = rawget(_G, "SpokenEnv")
	local addon = type(env) == "table" and rawget(env, "Addon")
	if not (addon and addon.Profile) then return nil end
	local ok, frame = pcall(addon.Profile, addon, "Frame")
	return ok and type(frame) == "table" and frame or nil
end

local function WhyLog(window, label)
	local entry = EntryOf(window)
	if not (entry and ns.WhyLater) then
		Log(("why %s: not faded by Cinematic (no entry)"):format(label))
		return
	end
	ns.WhyLater(entry, function(ok, status, out)
		if not ok then
			Log(("why %s: error %s"):format(label, tostring(status)))
			return
		end
		local parts = {}
		for _, reason in ipairs(out or {}) do
			parts[#parts + 1] = ("[%s] %s%s"):format(tostring(reason.state), tostring(reason.text),
				reason.page and (" (" .. reason.page .. ")") or "")
		end
		Log(("why %s: %s | %s"):format(label, tostring(status), #parts > 0 and table.concat(parts, "; ") or "no reasons"))
	end)
end

-- Every SetAlpha / Show / Hide on the windows and their portraits, logged with
-- the caller (a hook can't be taken off: one with no run does nothing).
local hooked = {}
local function Watch(region, label)
	if not region or hooked[region] then return end
	hooked[region] = true
	local lastAlphaCaller
	hooksecurefunc(region, "SetAlpha", function(_, alpha)
		if not run then return end
		local caller = Caller()
		-- (A fade sets it every frame: logged when the caller changes, or at the ends.)
		if caller ~= lastAlphaCaller or alpha == 0 or alpha == 1 then
			lastAlphaCaller = caller
			Log(("%s SetAlpha(%s) by %s"):format(label, Num(alpha), caller))
		end
	end)
	for _, method in ipairs({ "Show", "Hide" }) do
		hooksecurefunc(region, method, function()
			if run then Log(("%s %s() by %s"):format(label, method, Caller())) end
		end)
	end
end

-- Ten times a second: the windows' states, a window coming up, the problems.
local function Tick()
	local now = GetTime()
	local cine = ns.lastCinematic and true or false
	local playing, style, hidePortrait = Spoken()
	local head = ("CineMode %s | enabled %s, Advanced Frames page %s, rows narrator %s minimal %s subtitles %s | Spoken playing %s, " ..
		"style %s, hide portrait %s"):format(tostring(cine), tostring(ns.db.enabled), tostring(ns.db.handleAddonFrames),
		tostring(ns.db.addonFrames and ns.db.addonFrames.spokenNarrator), tostring(ns.db.addonFrames and ns.db.addonFrames.spokenMinimal),
		tostring(ns.db.addonFrames and ns.db.addonFrames.spokenSubtitles),
		tostring(playing), style, hidePortrait)
	if head ~= run.last.head then
		run.last.head = head
		Log(head)
	end
	for _, name in ipairs(WINDOWS) do
		local window = _G[name]
		if window then
			local short = SHORT[name]
			Watch(window, short)
			local model, host = ModelOf(name, window)
			Watch(model, short .. " model")
			local entry = EntryOf(window)
			local line = ("%s: %s | Cinematic %s | host %s, kind %s | model %s"):format(short, State(window),
				entry and ("fade %s base %s applied %s"):format(Num(entry.alpha), Num(entry.baseAlpha), Num(entry.applied)) or "not faded",
				State(host), tostring(host and host.active), State(model))
			if line ~= run.last[name] then
				run.last[name] = line
				Log(line)
			end
			-- (A window coming up: its reasons, and two shots.)
			local visible = Call(window, "IsVisible") == true
			if visible and not run.wasVisible[name] and run.step then
				WhyLog(window, short)
				Shot(("%s came up, step %d"):format(short, run.step))
				C_Timer.After(2, function() if run then Shot(short .. " came up, 2 sec on") end end)
			end
			run.wasVisible[name] = visible
			-- The problems, once they've lasted half a second.
			local windowAlpha = Call(window, "GetEffectiveAlpha")
			local modelAlpha = model and Call(model, "GetAlpha")
			local modelUp = model and Call(model, "IsVisible") == true
			local readable = type(windowAlpha) == "number" and type(modelAlpha) == "number"
				and not (issecretvalue and (issecretvalue(windowAlpha) or issecretvalue(modelAlpha)))
			local bad
			if readable and modelUp and modelAlpha > windowAlpha + 0.2 then
				bad = ("HEAD LEFT: %s model alpha %s, window %s"):format(short, Num(modelAlpha), Num(windowAlpha))
			elseif readable and visible and windowAlpha > 0.5 and modelUp and modelAlpha < 0.3 then
				bad = ("PORTRAIT HIDDEN: %s model alpha %s, window %s"):format(short, Num(modelAlpha), Num(windowAlpha))
			end
			local key = name .. (bad and bad:match("^%u+ %u+") or "")
			if bad and run.step then
				run.badSince[key] = run.badSince[key] or now
				if now - run.badSince[key] >= 0.5 and not run.badSeen[key .. run.step] then
					run.badSeen[key .. run.step] = true
					run.bad[run.step] = (run.bad[run.step] and run.bad[run.step] .. "; " or "") .. bad
					Log(("step %d %s"):format(run.step, bad))
					Shot(bad)
				end
			else
				for k in pairs(run.badSince) do
					if k:find(name, 1, true) == 1 then run.badSince[k] = nil end
				end
			end
		end
	end
end

-- The watch, once a run: Spoken on its Large Window, the ticker going.
local function Begin(r)
	if run then
		run.r = r
		return
	end
	run = { r = r, last = {}, wasVisible = {}, bad = {}, badSince = {}, badSeen = {} }
	-- (Large Window: the style with the 3D head the player saw left behind.)
	local frameConfig = SpokenFrameConfig()
	if frameConfig then
		r:Keep("spokenStyle", frameConfig.Style == nil and false or frameConfig.Style)
		frameConfig.Style = "classic"
	end
	r:Keep("cine", ns.lastCinematic and true or false)
	local versions = {}
	for _, name in ipairs({ ADDON_NAME, "Spoken", "Spoken_Quests", "DialogueUI", "Immersion", "EllesmereUI", "ElvUI" }) do
		if C_AddOns.IsAddOnLoaded(name) then
			local ok, version = pcall(C_AddOns.GetAddOnMetadata, name, "Version")
			versions[#versions + 1] = name .. " " .. (ok and tostring(version) or "?")
		end
	end
	Log(("start: build %s, %s, loaded: %s, Spoken's window %s"):format(tostring((select(4, GetBuildInfo()))),
		ns.isRetail and "retail" or "not retail", table.concat(versions, ", "), frameConfig and "Large Window" or "not found"))
	run.ticker = C_Timer.NewTicker(0.1, function()
		if not run then return end
		local ok, err = pcall(Tick)
		if not ok then Log("error " .. tostring(err)) end
	end)
end

local function Step(number, wantCine)
	return function(r)
		Begin(r)
		run.step = number
		local cine = ns.lastCinematic and true or false
		if cine ~= wantCine and Cinematic_ToggleCineMode then
			Log(("act: CineMode %s"):format(wantCine and "on" or "off"))
			Cinematic_ToggleCineMode()
		end
		r:Prompt(("CineMode %s. TALK TO A QUEST GIVER now and open a quest, so Spoken reads it aloud."):format(
			wantCine and "ON" or "OFF"), nil, STEP_TIME)
		r:Sleep(1)
		for _, name in ipairs(WINDOWS) do
			if _G[name] then WhyLog(_G[name], name .. " at step " .. number) end
		end
		r:Sleep(4)
		Shot(("step %d, 5 sec in"):format(number))
		r:Sleep(7)
		Shot(("step %d, 12 sec in"):format(number))
		r:Sleep(8)
		Shot(("step %d, 20 sec in"):format(number))
		r:Sleep(STEP_TIME - 20)
		run.step = nil
		local bad = run.bad[number]
		r:Verdict(bad == nil, ("CineMode %s: %s"):format(wantCine and "on" or "off", bad or "no HEAD LEFT, no PORTRAIT HIDDEN"))
	end
end

-- Spoken's window style and CineMode as they were (the end, or a cut-off run).
local function PutBack(extra)
	local said = {}
	if run and run.ticker then run.ticker:Cancel() end
	run = nil
	local frameConfig = SpokenFrameConfig()
	local style = extra and extra.spokenStyle
	if frameConfig and style ~= nil then
		if style == false or style == "<nil>" then style = nil end
		frameConfig.Style = style
		said[#said + 1] = "Spoken's style back to " .. tostring(style)
	end
	local was = extra and extra.cine
	if was ~= nil and was ~= "<nil>" and (ns.lastCinematic and true or false) ~= was and Cinematic_ToggleCineMode then
		Cinematic_ToggleCineMode()
		said[#said + 1] = "CineMode " .. (was and "on" or "off") .. " again"
	end
	return #said > 0 and table.concat(said, ", ") or "nothing to put back"
end

ns.TestKit.Define({
	name = "spokentest",
	key = "spokenTest",
	title = "Spoken portraits",
	about = "Spoken's narrator windows and their 3D portraits fade together, CineMode off and on",
	needs = "Spoken loaded, near a quest giver",
	cineMode = true, -- (the test turns CineMode off, then on, itself)
	files = { "Support/Spoken.lua" },
	putBack = PutBack,
	steps = {
		{ key = "off", title = "CineMode off: a quest giver talked to", run = Step(1, false) },
		{ key = "on", title = "CineMode on: a quest giver talked to", run = Step(2, true) },
	},
})

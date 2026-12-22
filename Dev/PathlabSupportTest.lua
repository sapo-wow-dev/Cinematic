-- PathLab's ready recipe and support test (/cine debug pathlab), for
-- Support/Pathlab.lua. Its folder is Pathlab; Forever only. Dev copy only.
-- (Tools/addon-kit/addons/Pathlab.md.)
--
-- What the recipe sets up: its setup wizard marked done (PathlabOptions.setupForm
-- and featureForm, so it never opens), its arrow set to Free (so the arrow has
-- a frame of its own as well as the services bar and the status box), and a
-- goal: a map pin a little east of you, made its goal with its own
-- "/pathlab pin" command. PathLab keeps everything else in a private table,
-- so it is reached by its saved settings (read live) and its slash command.
-- Everything is put back after: the settings as they were, the pin and the
-- goal cleared.
--
-- What the test checks that the addon kit can't see: each of its three frames
-- is found, hidden by its row, and PathLab's own redraw (its services setting
-- toggled twice, which runs its options redraw) doesn't bring it back. Not
-- here: hover on the services bar while faded (its frame takes no mouse, its
-- bar does): the addon test's "mouse" column logs it, and a FAIL there is the
-- cue for a follow-up step.
local _, ns = ...

local ROWS = { "pathlabPanel", "pathlabStatus", "pathlabArrow" }
local KEYS = { "setupForm", "featureForm", "arrowPlace", "panel", "text", "enabled", "eta" }

local function Effective(frame)
	local alpha = frame:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return ns.Flag(frame:IsVisible()) and alpha or 0
end

local function ForceRow(key, state)
	ns.db.frameForce[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

local function Opt(key)
	local saved = rawget(_G, "PathlabOptions")
	return type(saved) == "table" and saved[key] or nil
end

local function Say(command)
	local run = SlashCmdList and SlashCmdList.PATHLABROUTE
	if run then pcall(run, command) end
end

-- Ready: PathLab on, its three frames up (the bar, the status box with a goal,
-- the free arrow with a direction to point).
local function Frames() return ns.PathlabFind and ns.PathlabFind() or {} end
local function Shown(frame) return frame ~= nil and ns.Flag(frame:IsShown()) end

-- When a frame isn't found: the unnamed UIParent children shaped like one of
-- PathLab's (so the log shows what its parts really read as). At most 25.
local function Candidates(r)
	local count = 0
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		if count >= 25 then break end
		local ok, kids, regions = pcall(function() return frame:GetNumChildren(), frame:GetNumRegions() end)
		if ok and ns.Reachable(frame) and not frame:GetName()
			and ((kids == 0 and (regions == 2 or regions == 4)) or (kids >= 1 and regions == 1)) then
			local first = frame:GetRegions()
			local cr, cg, cb, ca
			pcall(function() cr, cg, cb, ca = first:GetVertexColor() end)
			local texture
			pcall(function() texture = first:GetTexture() end)
			count = count + 1
			r:Log(("  candidate: %d kids, %d regions, shown %s, mouse %s, movable %s, size %sx%s, first region %s color %s %s %s %s texture %s"):format(
				kids, regions, tostring(ns.Flag(frame:IsShown())), tostring(frame:IsMouseEnabled()), tostring(frame:IsMovable()),
				tostring(frame:GetWidth()), tostring(frame:GetHeight()), tostring(first and first:GetObjectType()),
				tostring(cr), tostring(cg), tostring(cb), tostring(ca), tostring(texture)))
		end
	end
end

ns.TestKit.DefineAddonReady("Pathlab", {
	about = "its setup done, a goal set, its arrow free: the services bar, status box and arrow up",
	ready = function()
		if not rawget(_G, "PathlabOptions") then return false, "its saved settings aren't in (not loaded)" end
		if Opt("enabled") == false then return false, "PathLab is switched off in its options" end
		local f = Frames()
		if not Shown(f.panel) then return false, "its services bar isn't up (option panel, or no frame made yet)" end
		if not Shown(f.status) then return false, "its status box isn't up (needs a goal, and the text option)" end
		if not Shown(f.arrow) then return false, "its free arrow isn't up (arrow set to Free, and a goal to point at)" end
		return true
	end,
	make = function(r)
		local saved = rawget(_G, "PathlabOptions")
		if type(saved) ~= "table" then return end
		for _, key in ipairs(KEYS) do
			r:Keep("pathlab:" .. key, saved[key] == nil and "<nil>" or saved[key])
		end
		saved.setupForm, saved.featureForm = 1, 1
		saved.arrowPlace = "free"
		saved.eta = true -- (time to goal: the status box has text whenever there is a route)
		if saved.enabled == false then saved.enabled = true end
		-- Its services bar and status box only make their frames when its
		-- options redraw: its own /pathlab services twice does that and leaves
		-- the setting as it was (Pathlab.lua:3395-3401).
		Say("services")
		Say("services")
		-- A goal: a pin a little east of you on this map.
		local map = C_Map.GetBestMapForUnit("player")
		local position = map and C_Map.GetPlayerMapPosition(map, "player")
		if position and C_Map.SetUserWaypoint and UiMapPoint then
			local x, y = position:GetXY()
			r:Keep("pathlab:pin", true)
			C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, math.min(0.99, x + 0.06), y))
			Say("pin")
			r:Log("set a map pin 0.06 east of you and made it PathLab's goal (/pathlab pin)")
		else
			r:Log("no map position here (an instance?): no pin set")
		end
		-- Up to 20 s, then on: a frame that never shows is the test's answer
		-- (ready says which), not a wait with no end (q6b52 stuck here).
		for _ = 1, 40 do
			local f = Frames()
			if Shown(f.panel) and Shown(f.status) and Shown(f.arrow) then break end
			r:Sleep(0.5)
		end
		local f = Frames()
		r:Log(("after the wait: bar %s, status box %s, arrow %s (found / shown)"):format(
			tostring(f.panel ~= nil) .. "/" .. tostring(Shown(f.panel)), tostring(f.status ~= nil) .. "/" .. tostring(Shown(f.status)),
			tostring(f.arrow ~= nil) .. "/" .. tostring(Shown(f.arrow))))
		if not (f.panel and f.status and f.arrow) then Candidates(r) end
		-- Whose each is in our fade (q6b52: the rows found none of them, the
		-- services bar sat in the "@Pathlab" group): the group of its entry.
		r:Sleep(6) -- (a scan or two)
		for _, kind in ipairs({ "panel", "status", "arrow" }) do
			local frame = Frames()[kind]
			local group = "not managed"
			for _, entry in ipairs(ns.managed or {}) do
				if entry.frame == frame then group = tostring(entry.group) break end
			end
			r:Log(("  %s is in group: %s (faded %s)"):format(kind, frame and group or "(no frame)", tostring(frame and ns.IsFaded(frame))))
		end
		-- The free arrow on screen? (qfc11: its row passed, but no arrow could be
		-- seen in the shots.) Where it is and what its parts read.
		local arrow = Frames().arrow
		if arrow then
			local left, bottom, width, height = arrow:GetRect()
			r:Log(("  arrow frame: rect %s %s %s %s, scale %s, alpha %s (effective %s), strata %s, parent %s"):format(
				tostring(left), tostring(bottom), tostring(width), tostring(height), tostring(arrow:GetEffectiveScale()),
				tostring(arrow:GetAlpha()), tostring(arrow:GetEffectiveAlpha()), tostring(arrow:GetFrameStrata()),
				tostring(arrow:GetParent() and arrow:GetParent():GetName())))
			local art, text = arrow:GetRegions()
			r:Log(("  arrow art: shown %s, alpha %s, rotation %s, color %s; text %s \"%s\""):format(
				tostring(art and art:IsShown()), tostring(art and art:GetAlpha()),
				tostring(art and art.GetRotation and art:GetRotation()),
				tostring(art and select(1, art:GetVertexColor())), tostring(text and text:IsShown()),
				tostring(text and text:GetText())))
		end
	end,
	putBack = function(extra)
		local saved = rawget(_G, "PathlabOptions")
		if type(saved) == "table" then
			for _, key in ipairs(KEYS) do
				local was = extra["pathlab:" .. key]
				if was ~= nil then saved[key] = was ~= "<nil>" and was or nil end
			end
		end
		if extra["pathlab:pin"] then
			Say("clear")
			if C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
		end
		return "PathLab's settings as they were, its pin and goal cleared"
	end,
	guide = {
		"If PathLab's setup window is open, close it",
		"Open the world map and Shift-click a spot in this zone (PathLab's click key sets its goal)",
		"Type /pathlab and set Arrow to Free in the options",
	},
})

ns.TestKit.Define({
	name = "pathlab",
	key = "pathlabSupportTest",
	title = "PathLab bar, status box and arrow",
	about = "PathLab's services bar, status box and free arrow each fade by their own row, stay faded through its redraws, and come back",
	needs = "PathLab on (Forever), outside an instance",
	gamepad = false,
	context = function()
		local f = Frames()
		return ("PathLab up: %s, bar: %s, status: %s, arrow: %s"):format(tostring(ns.AddonUp("Pathlab")),
			tostring(f.panel ~= nil), tostring(f.status ~= nil), tostring(f.arrow ~= nil))
	end,
	putBack = function(extra)
		for _, key in ipairs(ROWS) do
			local was = extra["force:" .. key]
			if was ~= nil then ForceRow("addon:" .. key, was ~= "<nil>" and was or nil) end
			local on = extra["on:" .. key]
			if on ~= nil then ns.SetAddonFramesOn(key, on ~= "<nil>" and on or nil) end
		end
		return "PathLab rows as they were"
	end,
	steps = {
		{ key = "setup", title = "PathLab set up", seconds = 20, run = function(r)
			if not ns.AddonUp("Pathlab") then r:Fail("PathLab isn't loaded") return end
			for _, key in ipairs(ROWS) do
				r:Keep("force:" .. key, ns.db.frameForce["addon:" .. key] or "<nil>")
				local on = ns.db.addonFrames[key]
				r:Keep("on:" .. key, on == nil and "<nil>" or on)
				ns.SetAddonFramesOn(key, true)
			end
			r:AddonReady("Pathlab")
			local f = Frames()
			r:Verdict(f.panel ~= nil, "its services bar found")
			r:Verdict(f.status ~= nil, "its status box found")
			r:Verdict(f.arrow ~= nil, "its free arrow found")
				-- All three up, each on a solid backing so the shot shows what
				-- is drawn (the arrow's art and text) and where.
				r:Sleep(1.1)
				r:Shot("all three PathLab frames up", { behind = { f.panel, f.status, f.arrow } })
		end },
		{ key = "rows", title = "each frame by its row (hands off)", seconds = 45, run = function(r)
			local names = { pathlabPanel = "panel", pathlabStatus = "status", pathlabArrow = "arrow" }
			for _, key in ipairs(ROWS) do
				local frame = Frames()[names[key]]
				if not frame then
					r:Skip(key .. ": no frame")
				else
					ForceRow("addon:" .. key, "hide")
					r:Sleep(2.5)
					local alpha = Effective(frame)
					r:Verdict(alpha ~= nil and alpha < 0.05, ("%s hidden by its row (%s)"):format(key, tostring(alpha)))
					r:Verdict(ns.Flag(frame:IsShown()), key .. " still shown (faded, not closed)")
						-- No backing here: a backing draws even on a hidden frame.
						r:Shot(key .. " hidden by its row")
					-- Its own redraw: its services setting toggled twice runs its
					-- options redraw (Lines, Services, Setup). It doesn't set any of
					-- these frames' alpha, so this stays a check that nothing does.
					Say("services")
					Say("services")
					r:Sleep(2)
					alpha = Effective(frame)
					r:Verdict(alpha ~= nil and alpha < 0.05, ("%s stays hidden through PathLab's own redraw (%s)"):format(key, tostring(alpha)))
					r:Log(("%s: mouse enabled %s, faded %s"):format(key, tostring(frame:IsMouseEnabled()), tostring(ns.IsFaded(frame))))
					ForceRow("addon:" .. key, "show")
					r:Sleep(2.5)
					alpha = Effective(frame)
					r:Verdict(alpha ~= nil and alpha > 0.3, ("%s comes back (%s)"):format(key, tostring(alpha)))
						r:Shot(key .. " back", { behind = frame })
					ForceRow("addon:" .. key, nil)
				end
			end
		end },
		{ key = "done", title = "done", run = function(r)
			r:Log("PathLab rows and settings are put back at the end of the run")
		end },
	},
})

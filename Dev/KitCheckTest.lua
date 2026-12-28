-- /cine debug kitcheck: the test kit (Dev/TestKit.lua) proving itself in
-- game, and the example to copy for a new test. Nothing for you to do: it
-- runs, takes two screenshots and says DONE. Steps:
--   1 probe     probe lines: a plain read, a secret one (Forever's mana,
--               rule forever.unitpower.mana-secret), an erroring call (PASS/FAIL)
--   2 set       a setting changed through the kit: its undo saved in
--               CinematicDB.kitCheckTestUndo before the change (PASS/FAIL)
--   3 cinemode  CineMode off while the test runs (PASS/FAIL)
--   4 wait      WaitFor with a check that comes true in 2 s, no time limit:
--               it resumes, with the value (PASS/FAIL)
--   5 shots     three paced screenshots in the log, the second with a
--               background behind a small frame, the third behind a text
--               (PASS/FAIL)
--   6 popupbox  the box under a popup with the secure Reload cover: placed
--               at its spot, anchored to the screen, not to it (PASS/FAIL)
--   8 mustbeon  what a step says must be on (on = { ... }): a setting, CineMode,
--               a game setting and a function, each read on and off (PASS/FAIL)
--   9 offstop   a step whose setting is off on purpose: it ends before its
--               verdict (a SKIP, "setup not met")
--  10 offafter  the step after it runs, and that verdict was never said (PASS/FAIL)
--  11 skip      a SKIP verdict with why
--  12 old       the old tests wrapped (Dev/TestKitWrap.lua): how many, none
--               missing; a stand-in with its own log and one writing into the
--               main log, through the real wrapper (PASS/FAIL)
-- At the end the setting is put back (checked in the log's put back line).
-- Into CinematicDB.kitCheckTestLog. Dev copy only.
local _, ns = ...

local SETTING = "kitCheckProbe" -- (a key nothing reads: safe to change)

ns.TestKit.Define({
	name = "kitcheck",
	key = "kitCheckTest",
	title = "Test kit check",
	about = "the test kit proving itself: probes, undo, CineMode off, waits, screenshots, nothing to do",
	-- needs = "A mob to fight", -- where to be or what to have: the test queue's picker shows it
	-- (none here: hands off). Say it whenever a step waits on you without words, r:WaitFor(nil, ...).
	settings = { SETTING },
	cvars = { "nameplateShowAll", "Sound_EnableAllSound" },
	context = function() return "kit check: no setup needed" end,
	steps = {
		{ key = "probe", title = "probe lines", run = function(r)
			local ok, level = r:Probe("UnitLevel(player)", UnitLevel, "player")
			r:Verdict(ok and type(level) == "number", "a plain read logs its number")
			local okMana, mana = r:Probe({ label = "UnitPower(player,0)", rule = "forever.unitpower.mana-secret" },
				UnitPower, "player", 0)
			r:Log(("mana read secret: %s (Forever expects true, retail false out of combat)"):format(
				tostring(okMana and issecretvalue ~= nil and issecretvalue(mana) or false)))
			local okBad = r:Probe("error on purpose", function() error("on purpose") end)
			r:Verdict(not okBad, "an erroring call logs ok=false with its error, the run goes on")
		end },
		{ key = "set", title = "a setting changed, undo saved", run = function(r)
			local was = ns.db[SETTING]
			r:Set(SETTING, "kit check")
			local undo = CinematicDB.kitCheckTestUndo
			local saved = undo and undo.settings and undo.settings[SETTING]
			r:Verdict(ns.db[SETTING] == "kit check" and saved ~= nil and (saved == "<nil>") == (was == nil),
				("set, undo holds %s (was %s)"):format(tostring(saved), tostring(was)))
		end },
		{ key = "cinemode", title = "CineMode off for the run", run = function(r)
			r:Sleep(1.5) -- (the kit's keep-off check runs once a second)
			r:Verdict(not ns.IsCineModeOn(), "CineMode off")
		end },
		{ key = "wait", title = "a wait with no time limit", run = function(r)
			local at = GetTime() + 2
			local value = r:WaitFor(nil, { check = function() return GetTime() >= at and "came true" end })
			r:Verdict(value == "came true", "WaitFor resumed with its value: " .. tostring(value))
		end },
		{ key = "shots", title = "two paced screenshots", run = function(r)
			local before = CinematicDB.kitCheckTestLog and #CinematicDB.kitCheckTestLog or 0
			r:Shot("first")
			local spot = CreateFrame("Frame", nil, UIParent)
			spot:SetSize(200, 60)
			spot:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
			r:Shot("second, a background behind a 200x60 frame", { behind = spot })
			-- (A text: it has no strata of its own, the kit takes its frame's.
			-- It failed on one before, petname run q0509.)
			local words = spot:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			words:SetPoint("CENTER")
			words:SetText("kit check")
			local regions = select("#", spot:GetRegions())
			r:Shot("third, a background behind a text", { behind = words })
			-- (On the text's own frame, under its letters: a panel on UIParent
			-- covered a plate's name, run q4dc8.)
			r:Verdict(select("#", spot:GetRegions()) == regions + 1,
				"the text's background is a texture on its own frame (" .. regions .. " regions before)")
			spot:Hide()
			local found, backed = 0, 0
			for i = before + 1, #CinematicDB.kitCheckTestLog do
				local line = CinematicDB.kitCheckTestLog[i]
				if line:find("screenshot", 1, true) then found = found + 1 end
				if line:find("background behind 1 of 1 frame", 1, true) then backed = backed + 1 end
			end
			r:Verdict(found == 3, found .. " screenshot lines (the files: check log opens them)")
			r:Verdict(backed == 2, "the frame's and the text's shots had their backgrounds: " .. backed .. " of 2")
		end },
		-- The box under a popup with our secure Reload cover: placed at its
		-- spot, not anchored to it (hung on it, a fight locked the box and
		-- every countdown resize was blocked, x71 in addon kit run q1eb0).
		-- (Through ns.ShowPopup, as every popup of ours: with Forever's gamepad
		-- UI on, the game's StaticPopup_Show from here left the game's bindings
		-- blamed on us till /reload, SetPreferredGamepadInteractTarget forbidden
		-- in this step and in the next tests' Settings opens, queue run
		-- 2026-12-10 15:29; errors/known.lua gamepad-popup-from-test-code.)
		{ key = "popupbox", gameOnly = "the real box under a real popup", title = "the box under a Reload popup, not hung on it", run = function(r)
			StaticPopupDialogs.CINEMATIC_KITCHECK_POPUP = {
				text = "Test kit check: a popup like the Reload one (it closes by itself)",
				button1 = rawget(_G, "OKAY") or "Okay", cineReload = 1, -- (the secure cover laid over it, on Forever)
				timeout = 0, whileDead = true, hideOnEscape = true,
			}
			ns.ShowPopup("CINEMATIC_KITCHECK_POPUP")
			ns.PadTestBox("Test kit check", "the box under a popup")
			r:Sleep(0.6) -- (Place runs from its OnUpdate every 0.25 s)
			local box = ns.padTestBox
			local popup = ns.PopupVisible("CINEMATIC_KITCHECK_POPUP")
			r:Log(("popup: %s (gamepad UI %s)"):format(popup and (popup:GetName() or "a frame") or "none",
				tostring(ns.GamepadUIOn and ns.GamepadUIOn())))
			if not (box and popup) then
				ns.HidePopup("CINEMATIC_KITCHECK_POPUP")
				return r:Fail(("no box (%s) or no popup (%s)"):format(tostring(box ~= nil), tostring(popup ~= nil)))
			end
			local _, relativeTo = box:GetPoint(1)
			local restricted = box.IsAnchoringRestricted and ns.Flag(box:IsAnchoringRestricted())
			local gap = popup:GetBottom() * popup:GetEffectiveScale() - box:GetTop() * box:GetEffectiveScale()
			r:Log(("box anchored to %s, anchoring restricted %s, popup bottom to box top %.1f px"):format(
				relativeTo and (relativeTo:GetName() or "a frame") or "nil", tostring(restricted), gap))
			r:Shot("the box under the popup")
			ns.HidePopup("CINEMATIC_KITCHECK_POPUP")
			r:Verdict(not ns.PopupVisible("CINEMATIC_KITCHECK_POPUP"), "the popup closed")
			r:Verdict(relativeTo == UIParent, "the box is anchored to the screen, not the popup")
			r:Verdict(not restricted, "the box's anchoring isn't restricted")
			r:Verdict(gap > 0 and gap < 40 * box:GetEffectiveScale(), "the box sits just under the popup")
		end },
		{ key = "dragbox", gameOnly = "the real box and its place on screen", title = "the box moved by hand: the small buttons follow, right-click puts it back", run = function(r)
				-- (The user, 2026-12-18: "can we make these windows movable?" There is
				-- no real mouse here: the box's own drag-stop script is called after
				-- the box is set where a drag would leave it. The user's own saved
				-- spot is put back after.)
				local box, more = ns.padTestBox, ns.TestKit.moreButton
				local row = more and more:GetParent()
				if not (box and row) then
					return r:Skip(("no box (%s) or no small row (%s) to move"):format(tostring(box ~= nil), tostring(row ~= nil)))
				end
				local was = CinematicDB.kitBoxSpot
				local scale = box:GetEffectiveScale()
				local function Gap() return (row:GetBottom() - box:GetTop()) * scale end
				box:ClearAllPoints()
				box:SetPoint("TOP", UIParent, "BOTTOMLEFT", 300, 500)
				box:GetScript("OnDragStop")(box)
				r:Sleep(0.5) -- (the big holder's update moves the row)
				local x = box:GetCenter()
				local rowX = row:GetCenter()
				r:Log(("box top %.0f, centre %.0f; small row bottom %.0f, centre %.0f"):format(
					box:GetTop(), x, row:GetBottom(), rowX))
				r:Shot("the box dragged low left, its buttons over it")
				r:Verdict(box.spot ~= nil and CinematicDB.kitBoxSpot ~= nil, "the spot is kept and saved")
				r:Verdict(math.abs(rowX - x) < 2, ("the small row is over the box sideways (%.1f off)"):format(rowX - x))
				r:Verdict(Gap() > 0 and Gap() < 30 * scale, ("the small row sits just over the box (%.1f px)"):format(Gap()))
				box:GetScript("OnMouseUp")(box, "RightButton")
				r:Sleep(0.5)
				r:Verdict(box.spot == nil and CinematicDB.kitBoxSpot == nil, "right-click clears the spot")
				r:Verdict(select(2, box:GetPoint(1)) == UIParent and math.abs(box:GetTop() * scale
					- (UIParent:GetTop() * UIParent:GetEffectiveScale() - 120 * scale)) < 2, "the box is back at its top spot")
				r:Verdict(math.abs(row:GetCenter() - box:GetCenter()) < 2, "the small row is back above the middle")
				CinematicDB.kitBoxSpot = was
				if was then box.spot = { x = was.x, y = was.y } box.placed = nil end
			end },
		{ key = "mustbeon", title = "what must be on", run = function(r)
			r:Set(SETTING, true)
			r:Verdict(r:OnProblem({ SETTING }) == nil, "a setting that's on: no problem")
			r:Set(SETTING, false)
			local said = r:OnProblem({ SETTING }) or "nothing"
			r:Verdict(said:find(SETTING, 1, true) ~= nil, "a setting that's off is named: " .. said)
			said = r:OnProblem({ "cine" }) or "nothing"
			r:Verdict(said:find("CineMode is off", 1, true) ~= nil, "CineMode, off for this run, is named: " .. said)
			local now = (C_CVar and C_CVar.GetCVar or GetCVar)("Sound_EnableAllSound") -- (as the kit reads it)
			r:Verdict(r:OnProblem({ { cvar = "Sound_EnableAllSound", is = now } }) == nil, "a game setting as wanted: no problem")
			said = r:OnProblem({ { cvar = "Sound_EnableAllSound", is = "9" } }) or "nothing"
			r:Verdict(said:find("Sound_EnableAllSound", 1, true) ~= nil, "a game setting that differs is named: " .. said)
			said = r:OnProblem({ { "the thing", function() return false, "asleep" end } }) or "nothing"
			r:Verdict(said == "the thing is off (asleep)", "a function's own words: " .. said)
		end },
		{ key = "offstop", title = "a step whose setting is off, on purpose", on = { SETTING }, offOk = true, run = function(r)
			r:Set(SETTING, false)
			r:Verdict(false, "KITCHECK must never be said")
		end },
		{ key = "offafter", title = "the step after it still runs", run = function(r)
			local ended, said = false, false
			for _, line in ipairs(CinematicDB.kitCheckTestLog) do
				if line:find("SKIP offstop: setup not met", 1, true) then ended = true end
				if line:find("KITCHECK must never be said", 1, true) then said = true end
			end
			if not ended and not said then return r:Skip("the offstop step wasn't in this run") end
			r:Verdict(ended and not said, "the step ended before its verdict, and this one ran")
		end },
			{ key = "skip", title = "a skip", run = function(r)
			r:Skip("nothing to check here, on purpose")
		end },
		{ key = "old", title = "the old tests wrapped (Dev/TestKitWrap.lua)", run = function(r)
			-- The last run's stand-in log, as the /reload since saved it: its
			-- closing line is the wrapper's at PLAYER_LOGOUT.
			local last = CinematicDB.kitCheckStandInLog
			if type(last) == "table" then
				local closing
				for _, line in ipairs(last) do if line:find("kit at /reload:", 1, true) then closing = line end end
				r:Verdict(closing ~= nil, "the last run's closing line at /reload: " .. tostring(closing))
			else
				r:Skip("no last run's stand-in log yet: the next kitcheck after a /reload checks its closing line")
			end
			local count, missing = ns.TestKit.WrapState()
			-- (Every test is on the kit since 2026-11-29: the list is empty,
			-- the wrapper stays for a test brought in from elsewhere.)
			r:Verdict(#missing == 0, ("%d old tests wrapped at login, start function missing: %s"):format(
				count, #missing > 0 and table.concat(missing, ", ") or "none"))
			-- A stand-in with its own log, through the real wrapper.
			ns.KitCheckOwnStandIn = function(stop)
				if stop then table.insert(CinematicDB.kitCheckStandInLog, "stopped")
				else CinematicDB.kitCheckStandInLog = { "stand-in start" } end
			end
			ns.TestKit.WrapOld({ cmd = "kitcheck-own", fn = "KitCheckOwnStandIn", file = "KitCheckTest.lua",
				log = "kitCheckStandInLog" })
			ns.KitCheckOwnStandIn()
			ns.KitCheckOwnStandIn(true)
			ns.KitCheckOwnStandIn()
			local log, prev = CinematicDB.kitCheckStandInLog, CinematicDB.kitCheckStandInPrevLog
			local context = 0
			for _, line in ipairs(log) do if line:find("kit context: ", 1, true) then context = context + 1 end end
			r:Verdict(context > 0 and prev and prev[#prev] == "stopped",
				("own log: %d context line(s) on the new run, the run before kept (%s)"):format(context,
				prev and #prev .. " lines, last " .. tostring(prev[#prev]) or "NOT kept"))
			-- One writing into the main log, with the game's real ns.Log.
			ns.KitCheckMainStandIn = function() ns.Log("kitcheckmain", "a line from the stand-in") end
			ns.TestKit.WrapOld({ cmd = "kitcheckmain", fn = "KitCheckMainStandIn", file = "KitCheckTest.lua",
				category = "kitcheckmain" })
			ns.KitCheckMainStandIn()
			local copy, copied = CinematicDB.kitcheckmainKitLog, false
			for _, line in ipairs(copy or {}) do if line:find("a line from the stand-in", 1, true) then copied = true end end
			r:Verdict(copied, "main log line copied into kitcheckmainKitLog: " .. tostring(copied))
			-- (The own-log stand-in's log stays for the next run's closing-line
			-- check; the rest go.)
			CinematicDB.kitCheckStandInPrevLog, CinematicDB.kitcheckmainKitLog = nil, nil
		end },
	},
})

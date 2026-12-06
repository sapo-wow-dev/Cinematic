-- /cine debug xprepbars: the XP and rep bars a row each (StatusBars.lua,
-- 2026-12-06), in CineMode. Hands off, about 40 s:
--   1 split:  a faction watched (the test watches one if none is: rep takes
--             the game's main slot, XP the second), the Experience bar row
--             up (rule "always"), the Reputation bar row down ("never"):
--             the XP slot up, the rep slot faded. Then the other way round.
--   2 move:   the watch taken off: XP moves to the main slot, and the main
--             slot now goes with the Experience bar row.
--   3 reveal: both rows down; a crossing fed through the real check (the
--             last reading one step back): the XP slot up for its seconds,
--             rep's not; then rep's the same way.
--   4 swap:   both rows down, the game swaps its bars (a faction watched):
--             the highest alpha either slot reaches (the game fades a slot in
--             as it gets a bar: is it seen before our fade is back?).
--   5 page:   Menus & Info's Show Advanced page: its controls, overlaps, shot.
-- Into CinematicDB.xpRepBarsTestLog. Dev copy only.
local _, ns = ...

local MAIN, SECOND = "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer"
local REP, XP = 1, 4 -- (StatusTrackingBarInfo.BarsEnum)

-- (Each slot's stand-in, what Cinematic fades: StatusBars.lua.)
local STAND_IN = { [MAIN] = "CinematicStatusSlot1", [SECOND] = "CinematicStatusSlot2" }
-- How visible a slot's bar is: its shown bar's effective alpha (the game's
-- slot alpha, ours on its insides, the parent's). No bar: 0.
-- (q7010 read the slot's own alpha, which Cinematic set then.)
local function Alpha(name)
	local frame = _G[name]
	local bar = frame and frame.GetShownBar and frame:GetShownBar()
	if not (bar and frame:IsVisible()) then return 0 end
	local alpha = bar:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return -1 end
	return alpha
end
local function Holds(name)
	local frame = _G[name]
	return frame and frame.shownBarIndex
end
local function RowOf(name) return ns.statusSlotRow[STAND_IN[name]] end
local function Slots(r, label)
	local function One(name)
		local frame, standIn = _G[name], _G[STAND_IN[name]]
		return ("holds %s, seen %.2f (slot's own %.2f, ours %.2f), row %s, shown %s"):format(tostring(Holds(name)),
			Alpha(name), frame and frame:GetAlpha() or -1, standIn and standIn:GetAlpha() or -1,
			tostring(RowOf(name)), tostring(frame and frame:IsShown()))
	end
	r:Log(("%s: main %s; second %s"):format(label, One(MAIN), One(SECOND)))
end
-- The slot holding a kind now.
-- (The one in its row that holds a bar; an empty slot sits in rep's row.)
local function SlotOf(kind)
	for _, name in ipairs({ MAIN, SECOND }) do
		if RowOf(name) == kind and Holds(name) ~= -1 then return name end
	end
	return MAIN
end
-- (q31fc: the player frame and chat were up in the rep reveal's shot, not
-- in XP's. Which, and does Cinematic's list hold them?)
local HUD = { "PlayerFrame", "ChatFrame1", "TargetFrame", "MinimapCluster" }
local function HudAlpha(name)
	local frame = _G[name]
	local alpha = frame and frame:IsVisible() and frame:GetEffectiveAlpha() or 0
	if issecretvalue and issecretvalue(alpha) then return 0 end
	return alpha
end
-- (Up before the reveals already, your settings keeping it (q272b: a warlock's
-- minimap at 1.00 from the start): not counted. Only what a reveal brought up.)
local hudBefore = {}
local function HudBaseline()
	for _, name in ipairs(HUD) do hudBefore[name] = HudAlpha(name) > 0.5 end
end
local function HudUp()
	for _, name in ipairs(HUD) do
		if HudAlpha(name) > 0.5 and not hudBefore[name] then return name end
	end
	return false
end
local function HudLine(r, label)
	local shown = ns.CombatShownFrames and ns.CombatShownFrames() or {}
	local parts = {}
	for _, name in ipairs(HUD) do
		local frame = _G[name]
		local alpha = frame and frame:IsVisible() and frame:GetEffectiveAlpha() or 0
		if issecretvalue and issecretvalue(alpha) then alpha = -1 end
		parts[#parts + 1] = ("%s %.2f%s"):format(name, alpha, shown[name] and " (in the list)" or "")
	end
	r:Log(("%s, the HUD: %s; wake %s; CineMode %s"):format(label, table.concat(parts, ", "),
		tostring(ns.framesWake), tostring(ns.IsCineModeOn())))
end
-- (q4a45: the rep bar read 0.26 for 8 s with our stand-in at 0, and the
-- game never sets a bar's alpha. Who did: every SetAlpha on a slot's
-- children kept, with where it came from. Hooked once, for the test.)
local traced = {}
local trace = { on = false, lines = {} }
local function TraceSlots()
	for _, name in ipairs({ MAIN, SECOND }) do
		local frame = _G[name]
		for _, child in ipairs(frame and { frame:GetChildren() } or {}) do
			if not traced[child] then
				traced[child] = true
				local label = name:sub(1, 4) .. "." .. tostring(child:GetDebugName():match("[^%.]+$"))
				hooksecurefunc(child, "SetAlpha", function(_, alpha)
					if not trace.on or (issecretvalue and issecretvalue(alpha)) then return end
					if #trace.lines >= 40 then return end
					local from = debugstack(3, 1, 0):gsub("Interface[/\\]AddOns[/\\]", ""):gsub("%s+$", "")
					-- (Ours from the stand-in, every fade step: q27a6 showed them. Only others kept.)
					if from:find("StatusBars.lua", 1, true) then return end
					trace.lines[#trace.lines + 1] = ("%.2f %s %.2f by %s"):format(GetTime() % 100, label, alpha, from)
				end)
			end
		end
	end
end
local function TraceDump(r, label)
	r:Log(("%s: %d alpha set(s) on the slots' children"):format(label, #trace.lines))
	for _, line in ipairs(trace.lines) do r:Log("  " .. line) end
	wipe(trace.lines)
end
-- Each child of a slot: its alpha and shown; what we last gave the slot.
local function SlotDetail(r, label)
	for i, name in ipairs({ MAIN, SECOND }) do
		local frame, parts = _G[name], {}
		for _, child in ipairs(frame and { frame:GetChildren() } or {}) do
			if child:IsShown() then
				local alpha = child:GetAlpha()
				if issecretvalue and issecretvalue(alpha) then alpha = -1 end
				parts[#parts + 1] = ("%s %.2f"):format(tostring(child:GetDebugName():match("[^%.]+$")), alpha)
			end
		end
		r:Log(("%s, %s: ours given %.2f; fade in %s, out %s; shown children (alpha): %s"):format(label, name,
			ns.StatusBars.alpha[i] or -1, tostring(frame and frame.FadeInAnimation and frame.FadeInAnimation:IsPlaying()),
			tostring(frame and frame.FadeOutAnimation and frame.FadeOutAnimation:IsPlaying()), table.concat(parts, ", ")))
	end
end
local function Rules(r, xp, rep)
	local rules = {}
	for k, v in pairs(ns.db.frameRules or {}) do rules[k] = v end
	rules.xp, rules.rep = xp, rep
	r:Set("frameRules", rules)
end
local function WatchFirst(r)
	local api = C_Reputation
	local data = api.GetWatchedFactionData and api.GetWatchedFactionData()
	if type(data) == "table" and data.factionID and data.factionID ~= 0 then return false end
	for index = 1, api.GetNumFactions() do
		local each = api.GetFactionDataByIndex(index)
		if type(each) == "table" and not each.isHeader and each.name and each.name ~= "" then
			api.SetWatchedFactionByIndex(index)
			r:Log(("watching faction %d (%s) for the test"):format(index, tostring(each.name)))
			r:Keep("unwatch", true)
			return true
		end
	end
	return false
end

ns.TestKit.Define({
	name = "xprepbars",
	key = "xpRepBarsTest",
	title = "XP and rep bars: a row each, and the N% reveal",
	about = "each bar slot fades with its bar's row, follows it as the game swaps them; the N% reveal",
	needs = "A character below the top level with at least one reputation (it watches one itself)",
	gamepad = false,
	cineMode = true,
	settings = { "frameRules", "handleInfoBars", "showInInterface", "xpPeek", "xpPeekStep", "xpPeekTime", "repPeek",
		"repPeekStep", "repPeekTime" },
	files = { "StatusBars.lua", "Frames.lua", "Options.lua", "Dev/XpRepBarsTest.lua" },
	putBack = function(extra)
		local said = {}
		if extra.unwatch and C_Reputation.SetWatchedFactionByIndex then
			C_Reputation.SetWatchedFactionByIndex(0)
			said[#said + 1] = "faction watch taken off again"
		end
		if extra.cineWasOff and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			Cinematic_ToggleCineMode()
			said[#said + 1] = "CineMode off again"
		end
		return #said > 0 and table.concat(said, "; ") or "nothing of its own"
	end,
	steps = {
		-- (A report 2026-12-06: the XP bar up in CineMode, standing still, the
		-- Why window "can't tell". As you are, nothing changed: each slot, what
		-- it holds and how visible, its row and that row's Why; a SetAlpha
		-- trace for 6 s; a shot. FAIL: a slot seen up while its row says hidden.)
		{ key = "now", title = "the bars as they are now", seconds = 9, run = function(r)
			if not (ns.StatusBars and _G[MAIN]) then return r:Skip("no StatusBars.lua or no game bars") end
			r:Log(("CineMode %s, rules xp %s rep %s, handleInfoBars %s, showInInterface %s, rested %s"):format(
				tostring(ns.IsCineModeOn()), tostring((ns.db.frameRules or {}).xp), tostring((ns.db.frameRules or {}).rep),
				tostring(ns.db.handleInfoBars), tostring(ns.db.showInInterface), tostring(ns.framesRested)))
			-- (What StatusBars.lua saw since load, dev copy: applies, and anyone
			-- else's alpha on a held part, set back.)
			local boot = ns.statusBarTrace or {}
			r:Log(("since load: %d line(s)"):format(#boot))
			for _, line in ipairs(boot) do r:Log("  " .. line) end
			TraceSlots()
			trace.on = true
			-- (The slots looked at, so the frames pass notes them for Why: q8c0a
			-- read "Checking..." for 6 s without.)
			local look, own = ns.whyLook, not ns.whyLook
			look = look or {}
			ns.whyLook = look
			for _, e in ipairs(ns.managed or {}) do
				if e.frame == _G[STAND_IN[MAIN]] or e.frame == _G[STAND_IN[SECOND]] then look[e] = true end
			end
			local bad = {}
			for second = 1, 6 do
				r:Sleep(1)
				Slots(r, ("%d s"):format(second))
				for i, name in ipairs({ MAIN, SECOND }) do
					local standIn = _G[STAND_IN[name]]
					local entry
					for _, e in ipairs(ns.managed or {}) do if e.frame == standIn then entry = e break end end
					local why = "no entry"
					if entry and ns.why then
						local ok, _, status, out = pcall(ns.why.Explain, entry)
						why = ok and ("%s: %s"):format(tostring(status), tostring(out and out[1] and out[1].text))
							or ("error " .. tostring(_))
						if Alpha(name) > 0.5 and ((ok and status == "hidden") or (entry.alpha or 1) < 0.05) then
							bad[#bad + 1] = ("%d s slot %d (%s) seen %.2f, ours %.2f, Why %s"):format(second, i, name,
								Alpha(name), entry.alpha or -1, tostring(status))
						end
					end
					r:Log(("  slot %d %s: target %s, alpha %s, applied %s, our given %.2f; Why %s"):format(i, STAND_IN[name],
						tostring(entry and entry.target), tostring(entry and entry.alpha), tostring(entry and entry.applied),
						ns.StatusBars.alpha[i] or -1, why))
				end
				if second == 1 then
					SlotDetail(r, "at 1 s")
					-- (Whatever is drawn there: the slots' own textures, and any frame
					-- over each slot's middle, three levels down, seen past 0.05.)
					for _, name in ipairs({ MAIN, SECOND }) do
						local frame, parts = _G[name], {}
						for _, region in ipairs(frame and { frame:GetRegions() } or {}) do
							local a = region:GetAlpha()
							if region:IsShown() and not (issecretvalue and issecretvalue(a)) then
								parts[#parts + 1] = ("%s %.2f"):format(tostring(region:GetDebugName():match("[^%.]+$")), a)
							end
						end
						r:Log(("%s own textures: %s"):format(name, table.concat(parts, ", ")))
						local x, y
						if frame then x, y = frame:GetCenter() end
						if x and y then
							local seen = {}
							local function Walk(f, depth)
								if #seen >= 15 or not f:IsVisible() then return end
								local left, bottom, w, h = f:GetRect()
								local a = f:GetEffectiveAlpha()
								if left and not (issecretvalue and (issecretvalue(a) or issecretvalue(left)))
									and x >= left and x <= left + w and y >= bottom and y <= bottom + h and a > 0.05
									and w * h < UIParent:GetWidth() * UIParent:GetHeight() / 2 then
									seen[#seen + 1] = ("%s %.2f"):format(tostring(f:GetDebugName()), a)
								end
								if depth < 3 then
									for _, child in ipairs({ f:GetChildren() }) do Walk(child, depth + 1) end
								end
							end
							pcall(Walk, UIParent, 0)
							r:Log(("seen over %s's middle: %s"):format(name, #seen > 0 and table.concat(seen, ", ") or "nothing"))
						end
					end
					r:Shot("the bars as they are")
				end
			end
			trace.on = false
			if own and ns.whyLook == look then ns.whyLook = nil end
			TraceDump(r, "6 s as you are, by anything but StatusBars.lua")
			-- (And since load again: the drifts put back, StatusBars.lua's SB.Drift.)
			r:Log(("since load, at the end: %d line(s)"):format(#boot))
			for _, line in ipairs(boot) do r:Log("  " .. line) end
			r:Verdict(#bad == 0, #bad == 0 and "no slot seen up while Cinematic has it at 0 or Why says hidden"
				or table.concat(bad, "; "))
		end },
		-- (What the rows and the drift fix (94153dee) cost, each piece timed in
		-- a loop as it runs now, and the garbage it makes. As you are: nothing
		-- changed, the bars put back as they were.)
		{ key = "cost", title = "what the bars' code costs", seconds = 4, run = function(r)
			local SB = ns.StatusBars
			if not (SB and _G[MAIN]) then return r:Skip("no StatusBars.lua or no game bars") end
			local function Time(label, n, fn)
				collectgarbage("stop")
				local kb, t0 = collectgarbage("count"), debugprofilestop()
				for _ = 1, n do fn() end
				local ms = debugprofilestop() - t0
				local made = (collectgarbage("count") - kb) * 1024
				collectgarbage("restart")
				r:Log(("cost %s: %.2f us each (%d runs, %.2f ms), %.0f bytes made"):format(label, ms * 1000 / n, n, ms, made))
				return ms * 1000 / n, made
			end
			local i = 1
			local drift, driftMade = Time("SB.Drift, in step (the watch's read, every 0.25 s while faded)", 5000,
				function() SB.Drift(i) end)
			local apply = Time("SB.ApplyAlpha (one fade step or one put-back: ~26 SetAlpha + held hooks)", 500,
				function() SB.ApplyAlpha(i) end)
			-- (A held part set by someone else: the hook puts it back. Same frame, not drawn.)
			local part = (function()
				for p, slot in pairs(SB.held) do if slot == i and p.GetObjectType and p:GetObjectType() == "Frame" then return p end end
			end)()
			local held = part and Time("a held part set by someone else, put back by the hook", 500,
				function() part:SetAlpha(SB.alpha[i] == 1 and 0.5 or 1) end)
			-- (Every other faded frame's extra read in ReapplyIfChanged: entry.drift,
			-- kept on the entry; the frame's own field was 12.45 us, q0eb2.)
			local entries = ns.managed or {}
			local field = Time(("the drift read on all %d managed entries (one pass's worst)"):format(#entries), 200,
				function()
					for _, e in ipairs(entries) do
						local d = e.drift
						if d == nil then d = e.frame.CinematicDrift or false e.drift = d end
					end
				end)
			local old = Time(("...the old read, the frame's own field, %d frames"):format(#entries), 200,
				function() for _, e in ipairs(entries) do local _ = e.frame.CinematicDrift end end)
			r:Log(("cost the drift read: %.2f us a pass, was %.2f us"):format(field, old))
			local check = Time("SB.Check xp (on PLAYER_XP_UPDATE)", 2000, function() SB.Check("xp") end)
			-- (One list made once: the loop's own table made 72 bytes a run in q0eb2.)
			local list = {}
			local peek = ns.StatusBarPeekShown and Time("ns.StatusBarPeekShown (once per frames list)", 5000,
				function() ns.StatusBarPeekShown(list, GetTime()) end)
			local sort = Time("SB.Sort (on a game bar swap)", 2000, function() SB.Sort() end)
			SB.ApplyAlpha(i)
			r:Log(("cost a second at rest, faded: the watch's 4 drift reads %.2f us; one pass's field reads %.2f us"):format(
				drift * 4, field))
			-- (Thresholds: the watch's read under 5 us, a fade step under 100 us, no garbage from the per-tick parts.)
			r:Verdict(drift < 5 and driftMade < 1 and apply < 100 and (held or 0) < 50 and field < old and (peek or 0) < 5,
				("drift %.2f us (%.0f bytes), apply %.1f us, held %s us, field (all frames) %.1f us, check %.2f us, "
					.. "peek %s us, sort %.2f us"):format(drift, driftMade, apply, held and ("%.1f"):format(held) or "-",
					field, check, peek and ("%.2f"):format(peek) or "-", sort))
		end },
		{ key = "split", title = "each slot by its bar's row", seconds = 9, run = function(r)
			if not (ns.StatusBars and _G[MAIN]) then return r:Skip("no StatusBars.lua or no game bars") end
			if not ns.IsCineModeOn() then
				r:Keep("cineWasOff", true)
				Cinematic_ToggleCineMode()
			end
			TraceSlots()
			trace.on = true
			r:Set("handleInfoBars", true)
			r:Set("showInInterface", true)
			WatchFirst(r)
			Rules(r, "always", "never")
			r:Sleep(2.5)
			Slots(r, "XP up, rep down")
			local xpSlot, repSlot = SlotOf("xp"), SlotOf("rep")
			r:Verdict(Holds(MAIN) == REP and Holds(SECOND) == XP, "a faction watched: rep in main, XP in second")
			r:Verdict(Alpha(xpSlot) > 0.95 and Alpha(repSlot) < 0.05,
				("XP slot (%s) up, rep slot (%s) faded"):format(xpSlot, repSlot))
			r:Shot("XP bar up, rep bar hidden")
			Rules(r, "never", "always")
			r:Sleep(2.5)
			Slots(r, "rep up, XP down")
			r:Verdict(Alpha(repSlot) > 0.95 and Alpha(xpSlot) < 0.05, "rep slot up, XP slot faded")
			r:Shot("rep bar up, XP bar hidden")
		end },
		{ key = "move", title = "XP moves to the main slot", seconds = 4, run = function(r)
			if not C_Reputation.SetWatchedFactionByIndex then return r:Skip("no watch call") end
			Rules(r, "always", "never")
			C_Reputation.SetWatchedFactionByIndex(0)
			r:Sleep(2.5)
			Slots(r, "no faction watched")
			r:Verdict(Holds(MAIN) == XP and RowOf(MAIN) == "xp", "XP in main, main slot with the Experience row")
			r:Verdict(Alpha(MAIN) > 0.95, "the main slot (XP) up by its row")
			r:Shot("XP alone in the main slot")
		end },
		{ key = "reveal", title = "the N% reveal", seconds = 18, run = function(r)
			local SB = ns.StatusBars
			WatchFirst(r)
			Rules(r, "never", "never")
			r:Set("xpPeek", true) r:Set("xpPeekStep", 5) r:Set("xpPeekTime", 3)
			r:Set("repPeek", true) r:Set("repPeekStep", 5) r:Set("repPeekTime", 3)
			r:Sleep(2.5)
			Slots(r, "both rows down")
			HudLine(r, "before the reveals")
			HudBaseline()
			SlotDetail(r, "before the reveals")
			TraceDump(r, "the watch back on, both rows down")
			local xpSlot, repSlot = SlotOf("xp"), SlotOf("rep")
			r:Verdict(Alpha(xpSlot) < 0.05 and Alpha(repSlot) < 0.05, "both slots faded")
			for _, kind in ipairs({ "xp", "rep" }) do
				-- (A first reading, then the last one put a step back: the real check sees a crossing.)
				SB.Check(kind)
				local last = SB.last[kind]
				if last.bucket == nil then
					r:Log(kind .. ": nothing to read (top level, or no faction)")
				else
					last.bucket = last.bucket - 1
					local crossed = SB.Check(kind)
					r:Verdict(crossed, kind .. ": a step crossed starts the reveal")
					-- (q31fc: 0.81 at 1 s, still fading in: read at 2 s, of the 3 s hold.)
					r:Sleep(2)
					local up, other = SlotOf(kind), kind == "xp" and SlotOf("rep") or SlotOf("xp")
					Slots(r, kind .. " revealed")
					HudLine(r, kind .. " revealed")
					r:Verdict(Alpha(up) > 0.95 and Alpha(other) < 0.05, ("%s slot (%s) up, the other not"):format(kind, up))
					local hudUp = HudUp()
					r:Verdict(not hudUp, kind .. ": only the bar comes up (nothing down before it came up with it"
						.. (hudUp and (": " .. hudUp) or "") .. ")")
					r:Shot(kind .. " bar revealed")
					HudLine(r, kind .. " at its shot")
					r:Sleep(2.5)
					Slots(r, kind .. " reveal over")
					SlotDetail(r, kind .. " reveal over")
					TraceDump(r, kind .. " reveal")
					r:Verdict(Alpha(up) < 0.05, kind .. ": faded again after its 3 s")
				end
			end
		end },
		{ key = "swap", title = "the game swaps bars while both are hidden", seconds = 6, run = function(r)
			Rules(r, "never", "never")
			r:Set("xpPeek", false) r:Set("repPeek", false)
			r:Sleep(1.5)
			local top = { [MAIN] = 0, [SECOND] = 0 }
			local sampler = CreateFrame("Frame")
			sampler:SetScript("OnUpdate", function()
				for name in pairs(top) do
					local frame = _G[name]
					if frame and frame:IsVisible() then top[name] = math.max(top[name], Alpha(name)) end
				end
			end)
			C_Reputation.SetWatchedFactionByIndex(0)
			r:Sleep(1.5)
			WatchFirst(r)
			r:Sleep(2)
			sampler:SetScript("OnUpdate", nil)
			Slots(r, "after the swaps")
			r:Log(("highest alpha while hidden: main %.2f, second %.2f"):format(top[MAIN], top[SECOND]))
			-- (q7010: with the slots' own alpha at 0 the game's swap never ended, both slots empty.)
			r:Verdict(Holds(MAIN) == REP and Holds(SECOND) == XP, "the game's swap finished while hidden: rep in main, XP in second")
			r:Verdict(Alpha(MAIN) < 0.05 and Alpha(SECOND) < 0.05, "both faded again after the game's swaps")
			r:Verdict(top[MAIN] < 0.5 and top[SECOND] < 0.5, "no slot seen past half up while hidden (the game's fade-in)")
			-- (q4a45's 0.26: anything but ours setting a bar's alpha, steps 1-4.)
			trace.on = false
			SlotDetail(r, "after the swaps")
			local others = #trace.lines
			TraceDump(r, "steps 1-4, by anything but StatusBars.lua")
			r:Verdict(others == 0, ("only the stand-ins set the bars' alpha (%d other sets)"):format(others))
		end },
		{ key = "page", title = "the Show Advanced page", seconds = 5, run = function(r)
			r:Set("xpPeek", true) r:Set("repPeek", false)
			ns.OpenOptions("Info bars")
			r:Sleep(1.5)
			local controls = ns.infoBarsControls
			r:Verdict(controls ~= nil, "the page was made")
			if controls then
				local clear = true
				for i, control in ipairs(controls) do
					local hits = r:Overlaps(control, controls.root)
					if #hits > 0 then
						clear = false
						r:Log(("control %d overlaps: %s"):format(i, table.concat(hits, "; ")))
					end
				end
				r:Verdict(clear, "no control overlaps another")
			end
			r:Shot("Menus & Info, Show Advanced (XP on, rep off: greyed)")
			ns.TestKit.CloseSettings()
		end },
	},
})

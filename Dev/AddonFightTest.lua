-- /cine debug addonfight: the fight meter for the frames on the Addons > Loaded
-- rows (Conflicts.lua's ns.NoteAddonFight, ns.AddonFightLines; Frames.lua's
-- hooks; UI/GridRows.lua's dotInfo). The "addon" is a stand-in frame under a
-- made-up row (key fightKit, addon Cinematic, so it counts as loaded), put to
-- the real frame scan; its "addon" sets its alpha to full ten times a second.
-- Steps:
--   1 found    CineMode on; the row's frame is faded by the real scan (it has its
--              row's key); the stand-in fights it: counted, followed at once
--              from the 3rd, a row on Addons > Conflicts at the 6th (Both, not
--              asked at login), saved, the dot's lines say the numbers
--   2 picks    Theirs: the frame let go (yielded); Both: faded again; a stand-in
--              setting it every drawn frame: let be for a few seconds (back-off);
--              Ours: never let be
--   3 dot      a real grid row with the dot, hovered by you (one action): the
--              tooltip's lines are the fight lines under the usual one
--   4 reload   (only when the Conflicts page isn't made yet: it's made at login,
--              and a first fight in a session with none of its addons loaded has no
--              page till a reload) your Reload; the row is restored from the saved fight
--   5 page     Addons > Conflicts: the row is there, its three pick buttons work (a
--              click on each), nothing over it, a shot
--   6 clean    the stand-in stops, the row's fights forgotten
-- Into CinematicDB.addonFightTestLog (the kit's). Dev copy only (CinematicDev.toc).
local _, ns = ...

local Steps = ns.TestSteps
local KEY, FOLDER, FRAME = "fightKit", "Cinematic", "CinematicFightKitFrame"
local FIND_WITHIN = 25

local known = { key = KEY, addon = FOLDER, label = "Fight kit frame", short = "Fight kit frame",
	about = "its test frame", names = { FRAME }, loaded = true }
local ROW_ID = FOLDER .. ":fight:" .. KEY

-- (After the reload of step 4 the row is restored from the saved fight, which needs
-- its row known: put back at load while the test's flag stands. Dev copy only.)
if type(CinematicDB) == "table" and CinematicDB.addonFightKitPending then
	ns.ADDON_FRAMES[#ns.ADDON_FRAMES + 1] = known
end

local standIn, fighter, fastFight, holder

local function Entry()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == standIn and not entry.removed then return entry end
	end
	return nil
end
local function RowOf()
	for _, row in ipairs(ns.CONFLICTS or {}) do
		if row.id == ROW_ID then return row end
	end
	return nil
end
local function Within(seconds, check)
	local ends = GetTime() + seconds
	return function() return check() or GetTime() > ends end
end
local function Wake()
	ns.framesWake = "fight kit"
	if ns.WakeTick then ns.WakeTick("fight kit") end
end

-- The stand-in addon: full alpha ten times a second, or every drawn frame.
local function Fight()
	if fighter then fighter:Cancel() end
	fighter = C_Timer.NewTicker(0.1, function() if standIn then standIn:SetAlpha(1) end end)
end
local function FastFight(on)
	if not fastFight then fastFight = CreateFrame("Frame") end
	fastFight:SetScript("OnUpdate", on and function() if standIn then standIn:SetAlpha(1) end end or nil)
end
local function StopFights()
	if fighter then fighter:Cancel() end
	fighter = nil
	FastFight(false)
end

local function Clean()
	if type(CinematicDB) == "table" then CinematicDB.addonFightKitPending = nil end
	StopFights()
	if holder then holder:Hide() end
	if ns.ForgetAddonFight then ns.ForgetAddonFight(KEY) end
	for i = #ns.ADDON_FRAMES, 1, -1 do
		if ns.ADDON_FRAMES[i] == known then table.remove(ns.ADDON_FRAMES, i) end
	end
	if ns.ForgetFightNames then ns.ForgetFightNames() end
	if standIn then
		if ns.RemoveGroupFrames then ns.RemoveGroupFrames("addon:" .. KEY) end
		standIn:Hide()
	end
	if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
	return "stand-in stopped, its fights forgotten"
end

ns.TestKit.Define({
	name = "addonfight",
	key = "addonFightTest",
	title = "Addon fight meter",
	about = "a stand-in addon frame fighting CineMode's fade is counted, followed at once, a Conflicts row at 6, picks Both/Ours/Theirs, the dot's lines",
	needs = "out of a fight; hover one dot in step 3",
	gamepad = false,
	cineMode = true, -- (the test turns CineMode on itself, and off at the end)
	settings = { "handleFrames", "handleAddonFrames" },
	files = { "Conflicts.lua", "Frames.lua", "UI/GridRows.lua" },
	putBack = Clean,
	context = function()
		local saved = {}
		for key, folder in pairs(ns.db.addonFights or {}) do saved[#saved + 1] = key .. "=" .. tostring(folder) end
		return ("CineMode %s, fights saved before: %s"):format(tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
			#saved > 0 and table.concat(saved, ", ") or "none")
	end,
	steps = {
		{ key = "found", title = "a stand-in fights a faded addon frame: counted, followed, a row", handsOff = true, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			-- (Why the Conflicts page was made at q38af's login with Cinematic alone: its
			-- rows and the addons it asks about, logged before anything is added.)
			local ids = {}
			for _, each in ipairs(ns.CONFLICTS) do ids[#ids + 1] = each.id end
			r:Log(("conflicts page made at login: %s; %d conflict row(s) before the test: %s"):format(
				tostring(ns.conflictsPageMade), #ids, #ids > 0 and table.concat(ids, ", ") or "none"))
			local saved = {}
			for key, folder in pairs(ns.db.clashesFound or {}) do saved[#saved + 1] = "clash " .. key .. "=" .. tostring(folder) end
			for key, folder in pairs(ns.db.addonFights or {}) do saved[#saved + 1] = "fight " .. key .. "=" .. tostring(folder) end
			r:Log("saved clashes and fights at the start: " .. (#saved > 0 and table.concat(saved, ", ") or "none"))
			r:Set("handleFrames", true)
			r:Set("handleAddonFrames", true)
			if not standIn then
				standIn = CreateFrame("Frame", FRAME, UIParent)
				standIn:SetSize(220, 50)
				standIn:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
				local tex = standIn:CreateTexture(nil, "BACKGROUND")
				tex:SetAllPoints()
				tex:SetColorTexture(0.1, 0.4, 0.8, 0.9)
				local text = standIn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
				text:SetPoint("CENTER")
				text:SetText("fight kit stand-in")
			end
			standIn:Show()
			standIn:SetAlpha(1)
			ns.ADDON_FRAMES[#ns.ADDON_FRAMES + 1] = known
			ns.ForgetFightNames()
			Steps.Cine(r, true)
			Wake()
			local entry
			r:WaitFor("CineMode fading the stand-in", { handsOff = true, check = Within(10, function()
				entry = Entry()
				return entry ~= nil and entry.alpha == 0
			end) })
			entry = Entry()
			r:Verdict(entry ~= nil, "the real scan picked the stand-in up as an addon row's frame")
			if not entry then return end
			r:Verdict(entry.addonKey == KEY and entry.group == "addon:" .. KEY, ("its row's key %s, group %s"):format(
				tostring(entry.addonKey), tostring(entry.group)))
			r:Verdict(entry.alpha == 0, "faded by CineMode (alpha " .. tostring(entry.alpha) .. ")")
			r:Log("followed at once before the fight: " .. tostring(ns.EntryHooked(entry)))
			local started = GetTime()
			Fight()
			r:WaitFor("The stand-in fighting it", { handsOff = true, check = Within(FIND_WITHIN, function()
				return ns.db.addonFights[KEY] ~= nil
			end) })
			local took = GetTime() - started
			entry = Entry() or entry
			r:Log(("meter: fN %s, fH %s, last minute %s, hooked %s, backoffs %s, after %.1f s"):format(tostring(entry.fN),
				tostring(entry.fH), tostring((entry.fC or 0) + (entry.fP or 0)), tostring(ns.EntryHooked(entry)),
				tostring(entry.backoffs), took))
			r:Verdict((entry.fN or 0) >= 6, "counted: " .. tostring(entry.fN))
			r:Verdict(ns.EntryHooked(entry), "followed at once from then on")
			r:Verdict(ns.db.addonFights[KEY] == FOLDER, "saved: " .. tostring(ns.db.addonFights[KEY]))
			local row = RowOf()
			r:Verdict(row and row.group == "frames" and row.addon == FOLDER, "a Frames row on Addons > Conflicts")
			r:Verdict(row and ns.ConflictPick(row) == "both" and not ns.ConflictUndecided(row),
				"picked Both (Auto), not asked at login")
			local lines = ns.AddonFightLines(KEY)
			for i, line in ipairs(lines or {}) do r:Log(("dot line %d: %s"):format(i, line)) end
			r:Verdict(lines and #lines >= 3 and lines[1]:find(tostring(entry.fN), 1, true) ~= nil, "the dot's lines say the count")
			local w = 0
			local flips, up = 0, nil
			local watch = CreateFrame("Frame")
			watch:SetScript("OnUpdate", function()
				local alpha = standIn:GetAlpha()
				if issecretvalue and issecretvalue(alpha) then return end
				w = w + 1
				local now = alpha > 0.5
				if up ~= nil and now ~= up then flips = flips + 1 end
				up = now
			end)
			r:Sleep(3)
			watch:SetScript("OnUpdate", nil)
			r:Verdict(flips == 0, ("followed: no flashes in 3 s (%d drawn frames, %d flips)"):format(w, flips))
			r:Shot("the stand-in faded while its addon sets it", { behind = standIn })
		end },
		{ key = "picks", title = "Theirs lets it go, Both backs off a fight loop, Ours never does", handsOff = true, run = function(r)
			local row = RowOf()
			if not row then return r:Skip("step 1 found no row") end
			ns.SetConflictPick(row, "theirs")
			Wake()
			r:WaitFor("CineMode letting it go", { handsOff = true, check = Within(6, function() return not ns.IsFaded(standIn) end) })
			r:Verdict(ns.FrameYieldedTo(standIn) == FOLDER, "Theirs: the frame yielded to " .. FOLDER)
			r:Verdict(not ns.IsFaded(standIn), "Theirs: CineMode let it go")
			r:Verdict(ns.AddonFightHooked(KEY) == false, "Theirs: a new frame of the row isn't followed at once")
			ns.SetConflictPick(row, "both")
			Wake()
			r:WaitFor("CineMode fading it again", { handsOff = true, check = Within(8, function()
				local e = Entry()
				return e ~= nil and e.alpha == 0
			end) })
			local entry = Entry()
			r:Verdict(entry ~= nil and entry.alpha == 0 and ns.FrameYieldedTo(standIn) == nil, "Both: faded again")
			-- A fight loop: every drawn frame.
			StopFights()
			entry.backoff, entry.backoffs = nil, nil
			FastFight(true)
			r:WaitFor("The stand-in at it every frame", { handsOff = true, check = Within(10, function()
				return (entry.backoffs or 0) > 0
			end) })
			local backed = entry.backoffs or 0
			r:Log(("loop: backoffs %d, fN %s"):format(backed, tostring(entry.fN)))
			r:Verdict(backed > 0, "Both: a frame set every drawn frame is let be for a few seconds")
			local lines = ns.AddonFightLines(KEY)
			local said = false
			for _, line in ipairs(lines or {}) do if line:find("30 times a second", 1, true) then said = true end end
			r:Verdict(said, "the dot's lines say it was let be")
			-- Ours: never.
			ns.SetConflictPick(row, "ours")
			r:Sleep(5.5) -- (the 5 s of the last back-off pass)
			entry.backoff, entry.backoffs = nil, nil
			r:Sleep(4)
			r:Verdict((entry.backoffs or 0) == 0 and not entry.backoff, "Ours: never let be in 4 s of the same loop")
			FastFight(false)
			Fight()
			ns.SetConflictPick(row, "both")
		end },
		{ key = "dot", title = "the dot's tooltip on a real grid row",
			proven = "addonfight run q326f: a real hover showed the usual line and the fight lines under it", needs = "hover the dot left of the test row", run = function(r)
			local row = RowOf()
			if not (row and ns.GridRow and ns.GRID_KIT) then return r:Skip("no row or no grid") end
			holder = holder or CreateFrame("Frame", nil, UIParent)
			holder:SetSize(560, 30)
			holder:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
			holder:Show()
			local back = holder:CreateTexture(nil, "BACKGROUND")
			back:SetAllPoints()
			back:SetColorTexture(0, 0, 0, 0.8)
			local name = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			name:SetPoint("LEFT", 24, 0)
			name:SetText("Fight kit frame")
			local grid = ns.GridRow(ns.GRID_KIT, holder, 200, { edit = true }, {
				band = 1, dot = true,
				dotInfo = function() return ns.AddonFightLines(KEY) end,
				always = { isOn = function() return false end, set = function() end, tip = "fight kit" },
			})
			grid:SetPoint("LEFT", holder, "LEFT", 200, 0)
			grid:Show()
			local hover
			for _, child in ipairs({ grid:GetChildren() }) do
				if child.IsMouseEnabled and child:IsMouseEnabled() and math.abs(child:GetWidth() - 16) < 1 then hover = child end
			end
			r:Verdict(hover ~= nil, "the dot's hover frame is on the row")
			if not hover then return end
			r:Shot("the test row with its dot", { behind = holder })
			r:WaitFor("Hover the dot at the left of the test row (above the blue box)", {
				check = function() return hover:IsMouseOver() and GameTooltip:IsShown() and GameTooltip:GetOwner() == hover end })
			r:Sleep(0.4)
			local texts = {}
			for i = 1, GameTooltip:NumLines() do
				local fs = _G["GameTooltipTextLeft" .. i]
				texts[#texts + 1] = fs and fs:GetText() or "?"
			end
			for i, text in ipairs(texts) do r:Log(("tooltip line %d: %s"):format(i, tostring(text))) end
			local usual, fights = false, false
			for _, text in ipairs(texts) do
				if text:find("Green means", 1, true) then usual = true end
				if text:find("set their own alpha", 1, true) then fights = true end
			end
			r:Verdict(usual, "the usual line is there")
			r:Verdict(fights, "the fight lines are under it")
			r:Shot("the dot's tooltip", { behind = { holder, GameTooltip } })
			holder:Hide()
		end },
		{ key = "reload", title = "your Reload, so the Conflicts page exists", run = function(r)
			if ns.conflictsPageMade then return r:Skip("the Conflicts page is made already: no reload needed") end
			local lines = ns.AddonFightLines(KEY)
			local said = false
			for _, line in ipairs(lines or {}) do if line:find("after a /reload", 1, true) then said = true end end
			r:Verdict(said, "the dot's pick line says the page comes after a /reload")
			if not ns.db.addonFights[KEY] then return r:Skip("no saved fight to restore") end
			StopFights()
			CinematicDB.addonFightKitPending = true
			r:WaitFor("Reload: the Conflicts page is made at login, and the fight is saved", {
				check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "page", title = "the row on Addons > Conflicts, its buttons, nothing over it", run = function(r)
			if not ns.conflictsPageMade then return r:Skip("no Conflicts page made, even after a reload") end
			local row = RowOf()
			r:Verdict(row ~= nil, "the row is there (restored from the saved fight)")
			if not row then return end
			r:Verdict(ns.db.addonFights[KEY] == FOLDER, "its fight is still saved: " .. tostring(ns.db.addonFights[KEY]))
			local ok, err = pcall(ns.OpenOptions, "Addon Conflicts")
			r:Sleep(1.2)
			r:Verdict(ok, "the page opened" .. (ok and "" or ": " .. tostring(err)))
			local frame
			for _, each in ipairs(ns.conflictPageRows or {}) do
				if each.conflict and each.conflict.id == ROW_ID and each:IsShown() then frame = each end
			end
			r:Verdict(frame ~= nil, "its row is drawn on the page")
			if not frame then return end
			r:Verdict(frame.addon:GetText() == FOLDER, "the Addon column: " .. tostring(frame.addon:GetText()))
			r:Verdict(not frame.name:IsTruncated(), "its name isn't cut short: " .. tostring(frame.name:GetText()))
			local shown = 0
			for _, b in ipairs(frame.picks.buttons) do if b:IsShown() then shown = shown + 1 end end
			r:Verdict(shown == 3, "Theirs, Ours and Both are all there: " .. shown)
			local labels = {}
			for _, b in ipairs(frame.picks.buttons) do labels[#labels + 1] = tostring(b.text:GetText()) end
			r:Verdict(labels[1] == "Theirs" and labels[2] == "Ours" and labels[3] == "Auto",
				"the buttons read " .. table.concat(labels, " / ") .. " (Both is called Auto on this row)")
			local panel = _G.SettingsPanel or UIParent
			local hits = r:Overlaps(frame, panel)
			r:Log("overlaps: " .. (#hits == 0 and "none" or table.concat(hits, ", ")))
			r:Verdict(#hits == 0, "nothing over the row")
			r:Verdict(ns.ConflictPick(row) == "both", "it starts at Both")
			r:Shot("Addons > Conflicts: the row at Both", { behind = frame })
			for i, pick in ipairs({ "theirs", "ours", "both" }) do
				local b = frame.picks.buttons[i]
				if b and b.pick == pick then b:Click() end
				r:Sleep(0.3)
				r:Verdict(ns.ConflictPick(row) == pick, "a click on " .. pick .. ": " .. tostring(ns.ConflictPick(row)))
			end
			r:Shot("Addons > Conflicts: clicked back to Both", { behind = _G.SettingsPanel })
		end },
		{ key = "clean", title = "the stand-in stops, its fights forgotten", handsOff = true, run = function(r)
			r:Log("put back: " .. Clean())
			r:Verdict(ns.db.addonFights[KEY] == nil and not ns.IsFaded(standIn), "forgotten: nothing saved, the frame not faded")
		end },
	},
})

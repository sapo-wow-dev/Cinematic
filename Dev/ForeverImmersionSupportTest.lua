-- /cine debug fisupport (dev copy only): ForeverImmersion and CineMode both
-- fading the game's HUD. ForeverImmersion writes its own alpha back on a game
-- frame the moment anything else changes it (ForeverImmersion.lua:459-463,
-- Tools/addon-kit/addons/ForeverImmersion.md), so with CineMode fading the
-- same frames a player saw the UI flicker (support case, 2026-12-10). Hands
-- off but for Reload clicks; out of a fight, no target (its idle column:
-- minimap, tracker and chat shown, the rest faded).
-- Support/ForeverImmersion.lua: its Addon Conflicts row, UI fading. Each
-- watch is every frame's alpha for 6 s, its turns counted (the flicker), and
-- the Minimap's Show/Hide flips.
--   solo      ForeverImmersion alone with Cinematic for the run
--   old       the support's frame yield off (ns.frameYieldOff): the fight
--             as before it, the flicker seen (run qd5bc's)
--   theirs    the row unpicked (Theirs): no flicker, and it leaves every
--             frame ForeverImmersion fades
--   fioff     its fading off (/fi toggle): no flicker, CineMode fades all
--   ours      the row on Ours: its Don't fade ticked (and kept to untick);
--             Reload, as the pick asks
--   oursafter after it: no flicker, CineMode fades all; the pick back to
--             Theirs unticks just those, and still no flicker
--   back      your addon list back
-- (qd5bc, before the support: both 64 turns; the HUD's Enable Page off 0,
-- the reply's fix; its fading off 0.)
-- Into CinematicDB.fiSupportTestLog.
local _, ns = ...

local ADDON = "ForeverImmersion"
-- (Game frames both fade, from its elements (its notes) and our HUD rows:
-- three it shows in its idle column, where the two want different alphas,
-- and three it fades, where they agree.)
local WATCHED = { "MinimapCluster", "ObjectiveTrackerFrame", "ChatFrame1", "MainActionBar", "PlayerFrame", "BuffFrame" }
local SETTLE, WATCH = 3, 6

local function FI()
	local db = rawget(_G, "FI_DBC")
	return type(db) == "table" and db or nil
end
local function Toggle()
	local slash = SlashCmdList and SlashCmdList.FOREVERIMMERSION
	if slash then slash("toggle") return true end
end
local function Loaded()
	local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	return IsLoaded(ADDON)
end

-- Ready: loaded and fading (on at login on a new install). Turned off, the
-- recipe turns it on as /fi toggle does, and off again after.
ns.TestKit.DefineAddonReady(ADDON, {
	about = "its fading on (it fades the HUD by itself out of fights)",
	ready = function()
		local db = FI()
		if not db then return false, "its settings (FI_DBC) aren't loaded" end
		return db.enabled ~= false, "its fading is off (/fi toggle)"
	end,
	make = function(r)
		local db = FI()
		if db and db.enabled == false and Toggle() then
			r:Keep("fiWasOff", true)
			r:Log("turned ForeverImmersion's fading on (as /fi toggle does)")
		end
	end,
	putBack = function(extra)
		local db = FI()
		if extra.fiWasOff and db and db.enabled ~= false and Toggle() then
			return "ForeverImmersion's fading turned off again"
		end
	end,
})

-- Each watched frame's alpha every frame for WATCH seconds (after SETTLE):
-- a turn is the alpha going the other way after moving more than a step, so
-- a fade in or out is no turn and a tug-of-war is one a frame. Also the
-- Minimap's Show/Hide flips (it hides it under a faded cluster).
local function Watch(r, label)
	local frames = {}
	for _, name in ipairs(WATCHED) do
		local f = rawget(_G, name)
		-- (Run qd5bc: PlayerFrame wasn't in the counts and nothing said why.)
		if f and f.GetAlpha then frames[#frames + 1] = { name = name, f = f, turns = 0, low = 1, high = 0, secret = 0 }
		else r:Log(("  %s: not watched (%s)"):format(name, f and "no GetAlpha" or "no such frame")) end
	end
	r:WaitFor(("Hands off, out of a fight, no target: settling (%s)"):format(label), { handsOff = true, seconds = SETTLE,
		check = function() return GetTime() >= (r.fiSettleEnd or 0) end })
	local sampler = CreateFrame("Frame")
	local minimapFlips, shownWas = 0, Minimap and ns.Flag(Minimap:IsShown())
	local samples, stop = 0, nil
	sampler:SetScript("OnUpdate", function()
		samples = samples + 1
		for _, w in ipairs(frames) do
			local a = w.f:GetAlpha()
			if issecretvalue and issecretvalue(a) then
				w.secret = w.secret + 1
			else
				-- (The first rise off 0 in the watch, and what stood then: run
				-- qe594's main bar came up to 0.81 on Ours with no fight, and
				-- nothing said why. Once per frame per watch.)
				if w.last and w.last <= 0.05 and a > 0.05 and not w.rose then
					local x, y = GetCursorPosition()
					w.rose = ("rose at +%.1f s: mouse over it %s, cursor %.0f,%.0f, Cinematic's up: %s"):format(
						GetTime() - (stop or GetTime()) + WATCH, tostring(ns.Flag(w.f:IsMouseOver())), x, y,
						ns.NotFadedList and ns.NotFadedList() or "?")
				end
				if w.last then
					local d = a - w.last
					if math.abs(d) > 0.02 then
						local dir = d > 0 and 1 or -1
						if w.dir and dir ~= w.dir then w.turns = w.turns + 1 end
						w.dir = dir
					end
				end
				w.last = a
				if a < w.low then w.low = a end
				if a > w.high then w.high = a end
			end
		end
		local shown = Minimap and ns.Flag(Minimap:IsShown())
		if shown ~= shownWas then minimapFlips = minimapFlips + 1 shownWas = shown end
	end)
	stop = GetTime() + WATCH
	r:WaitFor(("Hands off: watching the HUD's alpha (%s)"):format(label), { handsOff = true, seconds = WATCH,
		check = function() return GetTime() >= stop end })
	sampler:SetScript("OnUpdate", nil)
	local total = 0
	for _, w in ipairs(frames) do
		total = total + w.turns
		r:Log(("  %s: %d turns, alpha %.2f-%.2f, last read %s, secret %d of %d"):format(w.name, w.turns, w.low, w.high,
			w.last and ("%.2f"):format(w.last) or "never", w.secret, samples))
		if w.rose then r:Log("    " .. w.rose) end
	end
	r:Log(("  %s: %d frames sampled, %d turns in all, Minimap shown/hidden flips %d, CineMode %s, its fading %s"):format(
		label, samples, total, minimapFlips, tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
		tostring(FI() and FI().enabled)))
	return total, minimapFlips, frames
end

-- Watched frames left up (the last readable sample above 0.05). One whose
-- alpha was secret every time isn't judged: PlayerFrame on Forever, run q9fc6.
local function StillUp(r, frames)
	local up = {}
	for _, w in ipairs(frames) do
		if not w.last then
			r:Log(("  %s: not judged, its alpha was secret on all %d reads"):format(w.name, w.secret))
		elseif w.last > 0.05 then
			up[#up + 1] = ("%s %.2f"):format(w.name, w.last)
		end
	end
	return up
end

local function CineOn(r)
	r.cineAllowed = true
	if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		r:Log("CineMode turned ON by the test")
	end
end
local function CineOff(r)
	if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
	r.cineAllowed = nil
end
-- The UI fading row's pick (nil: unpicked, Theirs), the player's kept for
-- putBack; its onPick runs as a click on the page would.
local ROW_ID = "Forever Immersion:fadeUI"
local function Row()
	for _, row in ipairs(ns.CONFLICTS or {}) do
		if row.id == ROW_ID then return row end
	end
end
local function SetPick(r, pick)
	local row = Row()
	if not row then return false end
	ns.db.conflictPicks = type(ns.db.conflictPicks) == "table" and ns.db.conflictPicks or {}
	r:Keep("fiPick", ns.db.conflictPicks[ROW_ID] or "none")
	ns.db.conflictPicks[ROW_ID] = pick
	if row.onPick then row.onPick() end
	r:Log(("UI fading row: %s"):format(tostring(pick or "unpicked (Theirs)")))
	return true
end
-- Its frames CineMode has now (it should have none on Theirs).
local function Managed()
	local out = {}
	for _, entry in ipairs(ns.managed or {}) do
		-- (Managed and yielded at once: one SyncSwitches missed letting go.)
		if entry.frame and ns.FrameYieldedTo and ns.FrameYieldedTo(entry.frame) then
			out[#out + 1] = tostring(entry.name or entry.group)
		end
	end
	return out
end
local function Keys(t)
	local out = {}
	for key, on in pairs(type(t) == "table" and t or {}) do
		if on then out[#out + 1] = tostring(key) end
	end
	table.sort(out)
	return out
end
local function Calm(r)
	if not Loaded() then r:Skip(ADDON .. " isn't loaded") return false end
	if UnitAffectingCombat("player") or UnitExists("target") then
		r:WaitFor("Leave the fight and clear your target (Esc)", { check = function()
			return not UnitAffectingCombat("player") and not UnitExists("target")
		end })
	end
	return true
end

ns.TestKit.Define({
	name = "fisupport",
	key = "fiSupportTest",
	title = "ForeverImmersion support",
	about = "CineMode and ForeverImmersion fading the same HUD: the flicker counted, then with each one's fading off",
	needs = "WoW Forever, out of a fight, no target",
	gamepad = false,
	settings = { "handleFrames" },
	putBack = function(extra)
		if extra.fiPick == nil then return end
		ns.db.conflictPicks = type(ns.db.conflictPicks) == "table" and ns.db.conflictPicks or {}
		ns.db.conflictPicks[ROW_ID] = extra.fiPick ~= "none" and extra.fiPick or nil
		local row = Row()
		if row and row.onPick then row.onPick() end
		return "UI fading row back to " .. tostring(extra.fiPick)
	end,
	context = function()
		local db = FI()
		return ("ForeverImmersion loaded %s, fading %s, CineMode %s, HUD page %s"):format(tostring(Loaded()),
			tostring(db and db.enabled), tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(ns.db.handleFrames))
	end,
	steps = {
		{ key = "solo", title = "ForeverImmersion alone with Cinematic", run = function(r)
			if not ns.SoloAddons then return r:Skip("no solo here") end
			-- (By what's loaded, not this test's flag: run q668a found the flag
			-- left from qd5bc, stopped before its back step, with the addon not
			-- loaded, and skipped every step.)
			local solo = CinematicDB.soloAddons
			if Loaded() and type(solo) == "table" then return r:Log("already alone with Cinematic") end
			ns.SoloAddons(ADDON, true)
			CinematicDB.fiSupportSolo = true
			r:Log("solo for " .. ADDON .. ": " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
			r:WaitFor("Reload, for ForeverImmersion alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "old", title = "the support's yield off: the old flicker", run = function(r)
			if not Calm(r) then return end
			r:AddonReady(ADDON)
			r:Set("handleFrames", true)
			SetPick(r, nil)
			ns.frameYieldOff = true
			ns.frameYieldStamp = (ns.frameYieldStamp or 0) + 1
			CineOn(r)
			r.fiSettleEnd = GetTime() + SETTLE
			local turns, flips = Watch(r, "yield off")
			CineOff(r)
			ns.frameYieldOff = nil
			ns.frameYieldStamp = (ns.frameYieldStamp or 0) + 1
			-- (The A/B's "before": a FAIL here means no fight was seen, so the
			-- steps after prove nothing.)
			r:Verdict(turns >= 10 or flips >= 4, ("the fight without the support: %d alpha turns in %d s, %d Minimap flips"):format(
				turns, WATCH, flips))
		end },
		{ key = "theirs", title = "the row unpicked (Theirs): no flicker", run = function(r)
			if not Calm(r) then return end
			r:Set("handleFrames", true)
			SetPick(r, nil)
			r:Sleep(1.5) -- (the support's look, once a second)
			CineOn(r)
			r.fiSettleEnd = GetTime() + SETTLE
			local turns, flips = Watch(r, "Theirs")
			local ours = Managed()
			CineOff(r)
			r:Verdict(turns <= 1 and flips <= 1, ("no fight on Theirs: %d turns, %d Minimap flips"):format(turns, flips))
			r:Verdict(#ours == 0, "CineMode left all of its frames be" ..
				(#ours > 0 and ("; still ours: " .. table.concat(ours, ", ")) or ""))
		end },
		{ key = "fioff", title = "ForeverImmersion's fading off: no flicker, CineMode fades", run = function(r)
			if not Calm(r) then return end
			local db = FI()
			if not db then return r:Fail("no FI_DBC") end
			r:Set("handleFrames", true)
			local turnedOff = db.enabled ~= false and Toggle()
			r:Log("ForeverImmersion's fading off (/fi toggle): " .. tostring(FI().enabled))
			CineOn(r)
			r.fiSettleEnd = GetTime() + SETTLE
			local turns, flips, frames = Watch(r, "its fading off")
			local up = StillUp(r, frames)
			CineOff(r)
			if turnedOff then Toggle() r:Log("ForeverImmersion's fading back on: " .. tostring(FI().enabled)) end
			r:Verdict(turns <= 1 and flips <= 1, ("no fight with its fading off: %d turns, %d Minimap flips"):format(turns, flips))
			r:Verdict(#up == 0, "CineMode faded them all" .. (#up > 0 and ("; still up: " .. table.concat(up, ", ")) or ""))
		end },
		{ key = "ours", title = "the row on Ours: its Don't fade ticked, then Reload", run = function(r)
			if not Calm(r) then return end
			r:Set("handleFrames", true)
			if not SetPick(r, "ours") then return r:Fail("no UI fading row (Support/ForeverImmersion.lua)") end
			local db = FI()
			r:WaitFor(nil, { handsOff = true, seconds = 5, check = function()
				return type(CinematicCharDB) == "table" and CinematicCharDB.fiTicked ~= nil or nil
			end })
			local ticked = Keys(CinematicCharDB and CinematicCharDB.fiTicked)
			local alone = Keys(db and db.leaveAlone)
			r:Log(("ticked by us %d: %s; its Don't fade now %d: %s"):format(#ticked, table.concat(ticked, ", "),
				#alone, table.concat(alone, ", ")))
			r:Verdict(#ticked >= 12, ("its Don't fade ticked for its parts: %d"):format(#ticked))
			r:WaitFor("Reload (it takes Don't fade at a reload; the popup's Reload works too)", {
				check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "oursafter", title = "Ours after the reload: no flicker, CineMode fades; back to Theirs", run = function(r)
			if not Calm(r) then return end
			r:Set("handleFrames", true)
			CineOn(r)
			r.fiSettleEnd = GetTime() + SETTLE
			local turns, flips, frames = Watch(r, "Ours")
			local up = StillUp(r, frames)
			CineOff(r)
			r:Verdict(turns <= 1 and flips <= 1, ("no fight on Ours: %d turns, %d Minimap flips"):format(turns, flips))
			r:Verdict(#up == 0, "CineMode faded them all on Ours" .. (#up > 0 and ("; still up: " .. table.concat(up, ", ")) or ""))
			-- (Back to Theirs: just what we ticked unticked, live: no reload.)
			local ticked = Keys(CinematicCharDB and CinematicCharDB.fiTicked)
			SetPick(r, nil)
			r:WaitFor(nil, { handsOff = true, seconds = 5, check = function()
				return type(CinematicCharDB) == "table" and CinematicCharDB.fiTicked == nil or nil
			end })
			local db = FI()
			local left = {}
			for _, key in ipairs(ticked) do
				if db and type(db.leaveAlone) == "table" and db.leaveAlone[key] then left[#left + 1] = key end
			end
			r:Verdict(CinematicCharDB.fiTicked == nil and #left == 0, ("back to Theirs: our ticks gone (%d were ours%s)"):format(
				#ticked, #left > 0 and ("; still ticked: " .. table.concat(left, ", ")) or ""))
			CineOn(r)
			r.fiSettleEnd = GetTime() + SETTLE
			turns, flips = Watch(r, "Theirs again")
			CineOff(r)
			r:Verdict(turns <= 1 and flips <= 1, ("no fight back on Theirs: %d turns, %d Minimap flips"):format(turns, flips))
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.fiSupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.fiSupportSolo = nil
			ns.SoloAddons("off", true)
			r:Log("addon list put back")
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})

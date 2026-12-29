-- /cine debug flareuiplatefade: FlareUI's Nameplates module on (its own plates
-- drawn in a holder frame on each game plate, the game's unit frame hidden
-- under it): CineMode must fade those holders (Support/FlareUI.lua), and give
-- them back when it ends. Before the support only the game's hidden frame was
-- faded: the player's report "CineMode no longer touches names or plates".
--   1 plates  at least one FlareUI plate holder up on a game plate
--   2 fade    CineMode on for the run: every holder's alpha from us is below 1
--             (cinematicPlateAlpha) and its effective alpha is under 1; the
--             game's plate counts as hidden (ns.addonPlateHidden)
--   3 back    CineMode off again: no holder keeps our fade
-- Into CinematicDB.flareUIPlateFadeTestLog. Dev copy only.
local _, ns = ...

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

-- A game plate's unit token, from the fields the game and FlareUI use (q8167: two hostile plates on screen,
-- the test saw none: the one field read first was empty there). Nil when none is readable.
local function UnitOf(plate)
	local unit = Plain(plate.namePlateUnitToken) or Plain(plate.unitToken)
	if not unit and plate.UnitFrame then unit = Plain(plate.UnitFrame.unit) end
	return type(unit) == "string" and unit or nil
end

-- The game's answer, true only when it's readable and yes.
local function Hostile(unit)
	local ok, value = pcall(UnitCanAttack, "player", unit)
	return ok and Plain(value) == true
end

-- {holder, plate} of every FlareUI plate on a game plate now.
local function Holders()
	local out = {}
	local flare = _G.FlareUI
	local np = type(flare) == "table" and flare.Nameplates
	if type(np) ~= "table" or type(np.byUnit) ~= "table" or np.standDown then return out end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unit = UnitOf(plate)
		if unit then
			local p = np.byUnit[unit]
			if type(p) == "table" and type(p.holder) == "table" and p.gamePlate == plate then
				out[#out + 1] = { holder = p.holder, plate = plate, unit = unit, p = p }
			end
		end
	end
	return out
end

local seen = {} -- (the holders step 1 saw: step 2 reports each, even one that left since)
-- What Cinematic itself asked for per game plate (the alpha it passed to the addon plate hook): the test
-- compares a holder with that, not with a guess of what CineMode should do to a plate (qc184: a plate at
-- full could be the rule or the gap, the old verdict couldn't tell).
local asked, origHook = {}, nil
local function WatchAsks()
	if origHook ~= nil then return end
	origHook = ns.addonPlateAlpha or false
	ns.addonPlateAlpha = function(plate, alpha, bodyAlpha)
		asked[plate] = alpha == nil and 1 or alpha
		if origHook then origHook(plate, alpha, bodyAlpha) end
	end
end
local function StopWatching()
	if origHook ~= nil then
		ns.addonPlateAlpha = origHook or nil
		origHook = nil
	end
end

-- (q5a01: Cinematic asked no fade on any plate with CineMode on, out of a fight: the character's Nameplates
-- rows keep these kinds up in CineMode. The run turns the keep-up ticks off and the put-back restores them.)
-- (qd33e: with every kind off, three plates were still asked 1: the Enemies in yd row (plateAlwaysNearbyEnemies,
-- on by default then) is one of the unit rows. The fade phase has the kinds and the rows off; the kept phase turns that
-- row back on, the control.)
local KEEP_PREFIXES = { "plateCinematic", "plateAlways", "plateGroup" }
local KEEP_NAMES = {}
for _, kind in ipairs(ns.PLATE_KINDS) do KEEP_NAMES[#KEEP_NAMES + 1] = kind end
for _, row in ipairs(ns.PLATE_UNIT_ROWS) do KEEP_NAMES[#KEEP_NAMES + 1] = row end
local KEEP_KEYS = { "handlePlates" }
for _, name in ipairs(KEEP_NAMES) do
	for _, prefix in ipairs(KEEP_PREFIXES) do KEEP_KEYS[#KEEP_KEYS + 1] = prefix .. name end
end

-- One line about a holder's unit: its name, the game's say on attackable, and which distances ns.UnitWithinYards says
-- it is inside (the Enemies in yd row's own question).
local function Describe(e)
	local okName, name = pcall(UnitName, e.unit)
	local within = {}
	for _, yards in ipairs({ 10, 20, 30, 40 }) do
		local ok, inside = pcall(ns.UnitWithinYards or function() return nil end, e.unit, yards)
		within[#within + 1] = yards .. "yd " .. tostring(ok and Plain(inside))
	end
	return ("%s (%s), attackable %s, inside: %s"):format(tostring(e.unit), tostring(okName and Plain(name)),
		tostring(Hostile(e.unit)), table.concat(within, ", "))
end

-- Whether FlareUI's own name text under a holder is no brighter than the holder: the fade reaches the names.
-- (qa8d2: "no name text found" with the shot showing the name gone: a FontString may not answer GetEffectiveAlpha, so
-- its alpha is walked up its parents to the holder. Not found = not measured, no verdict: the shot judges it.)
local function EffectiveAlpha(region, stop)
	local alpha, node, guard = 1, region, 0
	while node and guard < 20 do
		local a = node.GetAlpha and Plain(node:GetAlpha())
		if type(a) ~= "number" then return nil end
		alpha = alpha * a
		if node == stop then return alpha end
		node = node.GetParent and node:GetParent()
		guard = guard + 1
	end
	return nil
end
local function NameLine(e)
	local fs = e.p and e.p.name
	if fs == nil or not fs.GetAlpha then
		return ("name text not found (p.name is a %s): not measured"):format(type(fs)), nil
	end
	local eff = EffectiveAlpha(fs, e.holder)
	local holderAlpha = Plain(e.holder:GetAlpha())
	local okText, text = pcall(fs.GetText, fs)
	if eff == nil or holderAlpha == nil then return "name text found, its alpha not readable: not measured", nil end
	local holderEff = Plain(e.holder:GetEffectiveAlpha())
	-- (The holder's own alpha is in eff: the name's own parents times the holder's. Compared with the holder's.)
	return ("name text %q shown %s, alpha through its parents to the holder %s (holder %s)"):format(tostring(okText and Plain(text)),
		tostring(Plain(fs:IsShown())), tostring(eff), tostring(holderEff)), eff <= (holderEff or 1) + 0.01
end

local function Moving() return (GetUnitSpeed("player") or 0) > 0 end

ns.TestKit.Define({
	name = "flareuiplatefade",
	key = "flareUIPlateFadeTest",
	title = "FlareUI plates fade in CineMode",
	about = "FlareUI's Nameplates module on: its plate holders fade with CineMode and come back",
	settings = KEEP_KEYS,
	files = { "Support/FlareUI.lua" },
	cineMode = true,
	gamepad = false,
	addons = { "FlareUI" },
	needs = "WoW Forever, FlareUI's Nameplates module on (Nameplates page, then reload), a few enemy mobs near you, out of a fight",
	putBack = function(extra)
		StopWatching()
		if extra.cineWasOn == true and not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
		return "CineMode back as it was, plate hook let go"
	end,
	steps = {
		{ key = "plates", title = "a FlareUI plate is up", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			-- (q2d9a: 0 game plates, Elwynn Forest. Now the screen says what's needed and waits for a hostile plate.)
			local function HostileUp()
				for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
					local unit = UnitOf(plate)
					if unit and Hostile(unit) then return true end
				end
				return false
			end
			if not HostileUp() then
				r:WaitFor("Stand next to a few hostile mobs outside a city, out of a fight, with their nameplates showing (press V if not). It goes on by itself.", {
					seconds = 90, check = HostileUp })
			end
			-- (qd3fc: the one mob inside 30 yd walked off before the control step. The run starts with one near.)
			local function NearHostile()
				for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
					local unit = UnitOf(plate)
					if unit and Hostile(unit) then
						local okR, reaction = pcall(UnitReaction, "player", unit)
						local okW, inside = pcall(ns.UnitWithinYards or function() return nil end, unit, 20)
						if okR and Plain(reaction) and Plain(reaction) <= 2 and okW and Plain(inside) == true then return true end
					end
				end
				return false
			end
			if not NearHostile() then
				r:WaitFor("Stand within about 15 yards of an enemy that is hostile (red), out of a fight. It goes on by itself.", {
					seconds = 60, check = NearHostile })
			end
			-- (qf001: you were walking, 7 yd/s: the plate held at step 1 was gone by step 2's check, 0 holders.)
			local still = GetTime() + 60
			r:WaitFor("Stop moving and stand still next to the mobs. It goes on by itself.", {
				seconds = 60, check = function() return (GetUnitSpeed("player") or 0) == 0 and HostileUp() or GetTime() >= still end })
			r:Sleep(1)
			r:Shot("plates up, CineMode already on (the log says)", { before = 0.4 })
			r:Log(("game plate cvars: nameplateShowEnemies %s, nameplateShowAll %s, nameplateShowFriends %s"):format(
				tostring(GetCVar("nameplateShowEnemies")), tostring(GetCVar("nameplateShowAll")), tostring(GetCVar("nameplateShowFriends"))))
			local list = Holders()
			local flare = _G.FlareUI
			local np = type(flare) == "table" and flare.Nameplates
			local db = type(flare) == "table" and flare.db and flare.db.profile and flare.db.profile.nameplates
			r:Log(("FlareUI plate holders up: %d; its Nameplates switch %s, ready %s, standing down %s; game plates up %d"):format(
				#list, tostring(db and db.enabled), tostring(np and np.ready), tostring(np and np.standDown),
				#C_NamePlate.GetNamePlates()))
			-- (q7a2d: switch on, ready, 1 game plate, 0 holders: what each plate is and what FlareUI holds.)
			local held = 0
			if type(np) == "table" and type(np.byUnit) == "table" then for _ in pairs(np.byUnit) do held = held + 1 end end
			r:Log(("FlareUI byUnit entries: %d"):format(held))
			for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
				local unit = UnitOf(plate)
				local plain = unit ~= nil
				local p = plain and type(np) == "table" and type(np.byUnit) == "table" and np.byUnit[unit] or nil
				r:Log(("game plate unit %s (namePlateUnitToken %s, unitToken %s), attackable %s, FlareUI has it %s, its gamePlate matches %s, holder %s"):format(
					plain and unit or "none readable", tostring(Plain(plate.namePlateUnitToken)), tostring(Plain(plate.unitToken)),
					tostring(plain and Hostile(unit)), tostring(p ~= nil),
					tostring(p and p.gamePlate == plate), tostring(p and p.holder ~= nil)))
			end
			if not (db and db.enabled) then
				return r:Abort("FlareUI's Nameplates module is off: turn it on in its window (Nameplates page), Reload Now, and queue again")
			end
			local hostile = 0
			for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
				local unit = UnitOf(plate)
				if unit and Hostile(unit) then hostile = hostile + 1 end
			end
			if hostile == 0 then
				return r:Abort("no hostile plate up (q7a2d had one friendly NPC plate): stand next to enemy mobs, outside a city")
			end
			if #C_NamePlate.GetNamePlates() == 0 then
				return r:Abort("no game plates up: stand near a few mobs and queue again")
			end
			r:Verdict(#list > 0, "at least one FlareUI plate on a game plate (its Nameplates module on, enemies near)")
			-- Baseline: CineMode off first (it is always on at the start), so step 2 is a real change and
			-- the plates are seen at their own look.
			local turnedOff = {}
			r:Set("plateAlwaysNearbyEnemies", true) -- (off at any distance to start since 2026-12-29)
			for _, name in ipairs(KEEP_NAMES) do
				for _, prefix in ipairs(KEEP_PREFIXES) do
					-- (The Enemies in yd row stays on for the kept step; the fade step turns it off.)
					if ns.db[prefix .. name] and not (prefix == "plateAlways" and name == "NearbyEnemies") then
						turnedOff[#turnedOff + 1] = prefix .. name
						r:Set(prefix .. name, false)
					end
				end
			end
			r:Log("keep-up ticks turned off for the run: " .. (#turnedOff > 0 and table.concat(turnedOff, ", ") or "none were on"))
			WatchAsks()
			if ns.IsCineModeOn() then
				r:Keep("cineWasOn", true)
				_G.Cinematic_ToggleCineMode()
			end
			r:Sleep(3)
			list = Holders()
			for _, e in ipairs(list) do
				e.base = Plain(e.holder:GetEffectiveAlpha())
				r:Log(("baseline (CineMode off) %s: effective alpha %s, our fade %s, Cinematic asked %s"):format(
					tostring(e.unit), tostring(e.base), tostring(Plain(e.holder.cinematicPlateAlpha)), tostring(asked[e.plate])))
			end
			seen = list
			r:Shot("CineMode off: baseline", { before = 0.4 })
			r:Sleep(1.2)
			-- (qfa06: turning CineMode off moved the camera, the one plate left the screen, 0 holders; a mob then attacked.)
			if InCombatLockdown() then return r:Abort("a mob attacked during the baseline: stay out of a fight, stand near mobs that don't come at you") end
			if #list == 0 then return r:Abort("no FlareUI plate was up after CineMode went off (the camera moved and the plates left the screen): stand where several mobs stay in view") end
			-- (q5a01: FlareUI's own look is 0.8 for a plate that isn't the target, so "full" was the wrong bar: with
			-- CineMode off no holder may carry our fade.)
			local free = 0
			for _, e in ipairs(list) do if Plain(e.holder.cinematicPlateAlpha) == nil then free = free + 1 end end
			r:Verdict(#list > 0 and free == #list, ("%d of %d holders carry no fade of ours with CineMode off"):format(free, #list))
		end },
		{ key = "kept", title = "CineMode on: a near enemy is kept, the others fade", run = function(r)
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r:Sleep(3)
			r:Shot("CineMode on, Enemies in yd row on", { before = 0.4 })
			r:Sleep(1.2)
			if InCombatLockdown() then return r:Abort("in a fight: Cinematic keeps plates up then, nothing to judge") end
			local list = Holders()
			if #list == 0 then return r:Abort("the plates went away before the check: stand still") end
			local matched, keptUp = 0, 0
			for _, e in ipairs(list) do
				local ours, ask = Plain(e.holder.cinematicPlateAlpha), asked[e.plate]
				local fine
				if ask and ask < 1 then fine = ours ~= nil and math.abs(ours - ask) < 0.02 else fine = ours == nil; keptUp = keptUp + 1 end
				if fine then matched = matched + 1 end
				r:Log(("%s: Cinematic asked %s, our fade %s, effective alpha %s: %s"):format(
					Describe(e), tostring(ask), tostring(ours), tostring(Plain(e.holder:GetEffectiveAlpha())), fine and "ok" or "MISMATCH"))
			end
			r:Verdict(keptUp > 0, ("the Enemies in yd row kept %d of %d plates up (0: no near enemy this time, nothing to judge)"):format(keptUp, #list))
			r:Verdict(matched == #list, ("%d of %d holders carry exactly what Cinematic asked"):format(matched, #list))
		end },
		{ key = "fade", title = "CineMode on, rows off: every plate fades", run = function(r)
			r:Set("plateAlwaysNearbyEnemies", false)
			r:Sleep(3)
			r:Shot("CineMode on, kinds and rows off: plates and names", { before = 0.4 })
			r:Sleep(1.2)
			if InCombatLockdown() then return r:Abort("in a fight: Cinematic keeps plates up then, nothing to judge") end
			local lv = {}
			for _, kind in ipairs(ns.PLATE_KINDS) do lv[#lv + 1] = kind .. " " .. tostring(ns.plates.KindLevel(kind)) end
			r:Log(("plate level %s; kind levels: %s; moving %s"):format(tostring(ns.plates.level), table.concat(lv, ", "), tostring(Moving())))
			-- (Every holder step 1 saw is reported, shown or not.)
			for _, e in ipairs(seen) do
				r:Log(("step-1 holder %s: shown %s, our fade %s, effective alpha %s, on its game plate %s, Cinematic asked %s"):format(
					Describe(e), tostring(Plain(e.holder:IsShown())), tostring(Plain(e.holder.cinematicPlateAlpha)),
					tostring(Plain(e.holder:GetEffectiveAlpha())), tostring(e.holder:GetParent() == e.plate), tostring(asked[e.plate])))
			end
			local list = Holders()
			if #list == 0 then return r:Abort("the plates went away before the check (you moved, or the mobs left range): stand still") end
			local wanted, matched, hiddenOk, namesOk, namesMeasured = 0, 0, 0, 0, 0
			for _, e in ipairs(list) do
				local ours = Plain(e.holder.cinematicPlateAlpha)
				local eff = Plain(e.holder:GetEffectiveAlpha())
				local ask = asked[e.plate]
				local hid = ns.addonPlateHidden and ns.addonPlateHidden(e.plate) and true or false
				if hid then hiddenOk = hiddenOk + 1 end
				local fine
				if ask and ask < 1 then
					wanted = wanted + 1
					fine = ours ~= nil and math.abs(ours - ask) < 0.02 and eff ~= nil and eff < 1
				else
					fine = ours == nil
				end
				if fine then matched = matched + 1 end
				local nameText, nameFine = NameLine(e)
				if nameFine ~= nil then namesMeasured = namesMeasured + 1 end
				if nameFine then namesOk = namesOk + 1 end
				r:Log(("%s: Cinematic asked %s, our fade %s, effective alpha %s, counted hidden %s: %s; %s"):format(
					Describe(e), tostring(ask), tostring(ours), tostring(eff), tostring(hid), fine and "ok" or "MISMATCH", nameText))
			end
			r:Verdict(wanted == #list, ("Cinematic asked for a fade on %d of %d plates with the kinds and rows off (all of them)"):format(wanted, #list))
			r:Verdict(matched == #list, ("%d of %d holders carry exactly what Cinematic asked"):format(matched, #list))
			r:Verdict(hiddenOk == #list, ("%d of %d game plates counted hidden under FlareUI's"):format(hiddenOk, #list))
			if namesMeasured > 0 then
				r:Verdict(namesOk == namesMeasured, ("%d of %d measured name texts are no brighter than their plate (the fade reaches the names)"):format(namesOk, namesMeasured))
			else
				r:Log("name text not measured on any holder: the shot of this step judges the names")
			end
			-- A claim run later (FlareUI's retry, reclaim pass, queued claims all call NP.Claim): the fade must hold or come back.
			local flare = _G.FlareUI
			local np = type(flare) == "table" and flare.Nameplates
			local claimed = 0
			if type(np) == "table" and type(np.Claim) == "function" then
				for _, e in ipairs(list) do
					local ok = pcall(np.Claim, e.unit)
					if ok then claimed = claimed + 1 end
				end
			end
			r:Sleep(1.5)
			local held = 0
			for _, e in ipairs(Holders()) do
				local ours, ask = Plain(e.holder.cinematicPlateAlpha), asked[e.plate]
				if ask and ask < 1 and ours ~= nil and math.abs(ours - ask) < 0.02 then held = held + 1 end
				r:Log(("after Claim %s: our fade %s, asked %s"):format(tostring(e.unit), tostring(ours), tostring(ask)))
			end
			r:Verdict(claimed == #list and held == #list, ("after NP.Claim on each holder (%d called), %d of %d still carry the fade"):format(claimed, held, #list))
		end },
		{ key = "back", title = "CineMode off: its plates come back", run = function(r)
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r:Sleep(3)
			r:Shot("CineMode off: plates back", { before = 0.4 })
			r:Sleep(1.2)
			local list, kept, back = Holders(), 0, 0
			for _, e in ipairs(list) do
				local eff = Plain(e.holder:GetEffectiveAlpha())
				if Plain(e.holder.cinematicPlateAlpha) then kept = kept + 1 end
				local base
				for _, was in ipairs(seen) do if was.holder == e.holder then base = was.base end end
				if base == nil then back = back + 1 -- (a plate that came up after the baseline: no baseline to hold it to)
				elseif eff and eff >= base - 0.05 then back = back + 1 end -- (FlareUI's own look may move up; only lower than its baseline is a miss)
				r:Log(("%s: our fade %s, effective alpha %s, baseline %s"):format(
					tostring(e.unit), tostring(Plain(e.holder.cinematicPlateAlpha)), tostring(eff), tostring(base)))
			end
			r:Verdict(#list > 0, "plates still up")
			r:Verdict(kept == 0, ("%d of %d holders still hold our fade"):format(kept, #list))
			r:Verdict(back == #list, ("%d of %d holders back at or above their baseline alpha"):format(back, #list))
		end },
	},
})

-- /cine debug autoauratip: the game's gamepad-only "new buff shows its own
-- tooltip" (Blizzard_BuffFrame BuffFrameMixin:Update > AddAuraForTooltip >
-- ShowNextAuraForTooltip: BuffFrameTooltip on the new aura's icon for 4 s,
-- queue of 3, debuffs first, CVar GamepadShowAutoAuraTooltip). It only runs
-- when the gamepad UI is on (InputUtil.IsGamepadUIEnabled at BuffFrame load
-- and in ShouldProcessTooltipQueue), so this asks whether OUR OWN copy can do
-- it with mouse and keyboard:
--   1 start  the game's side: gamepad UI, the CVar, BuffFrame's queue table,
--            BuffFrameTooltip (hands off)
--   2 calm   out of a fight you gain a buff: the new aura's id from UNIT_AURA,
--            its icon found on BuffFrame/DebuffFrame, our own tooltip on it by
--            aura id (PASS/FAIL), shot; and is the new aura the highest index
--            on its frame (PASS/FAIL: the fight step's way to pick it)
--   3 fight  in a fight you gain a buff or debuff: which frame's count grew
--            (#auraInfo, plain), our tooltip by index on its highest index
--            (PASS/FAIL), shot after it, your own cast's name logged to read
--            the shot against. (Run 3, 2026-11-30: in fights addedAuras and
--            aura ids error, SetUnitAuraByAuraInstanceID errors "secret while
--            tainted", buttonInfo tables are remade every update; by index works.)
-- Into CinematicDB.autoAuraTipTestLog. Dev copy only.
local _, ns = ...

local tip -- our own tooltip, never the game's GameTooltip or BuffFrameTooltip
local function Tip()
	if not tip then
		tip = CreateFrame("GameTooltip", "CinematicAutoAuraTipProbe", UIParent, "GameTooltipTemplate")
	end
	return tip
end

local function PadUI()
	return _G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled() == true or false
end

-- Every shown aura icon the game has for you: { button, harmful, info }.
local function Icons()
	local list = {}
	for _, pair in ipairs({ { _G.BuffFrame, false }, { _G.DebuffFrame, true } }) do
		local frame = pair[1]
		for _, button in ipairs(frame and frame.auraFrames or {}) do
			if button:IsShown() and button.hasValidInfo and type(button.buttonInfo) == "table" then
				list[#list + 1] = { button = button, harmful = pair[2], info = button.buttonInfo }
			end
		end
	end
	return list
end

-- The icons' buttonInfo tables (tables aren't secret), taken every frame: the
-- last one before an aura event says which icon that event made new. (Events
-- come before OnUpdate in a frame, so the last snapshot is from before it.)
-- (Run 3, 2026-11-30: the game remakes every buttonInfo table on each update,
-- so the tables tell nothing; the snapshot is now how many auras each frame
-- had, from its plain auraInfo list.)
local lastSnap = { buffs = 0, debuffs = 0 }
local function Counts()
	local b, d = _G.BuffFrame and _G.BuffFrame.auraInfo, _G.DebuffFrame and _G.DebuffFrame.auraInfo
	return { buffs = type(b) == "table" and #b or 0, debuffs = type(d) == "table" and #d or 0 }
end
local function Snap() lastSnap = Counts() end

-- The highest index on one frame (the game numbers auras in its own aura
-- order, BuffFrameMixin:UpdatePlayerBuffs: index = place in ForEachAura).
local function Highest(harmful)
	local best
	for _, it in ipairs(Icons()) do
		local index = it.info.index
		if it.harmful == harmful and type(index) == "number" and not (issecretvalue and issecretvalue(index))
			and (not best or index > best.info.index) then
			best = it
		end
	end
	return best
end

-- Your own casts (spell id plain in fights, rule in forever-fight-aura-apis):
-- which buff you put on, to read against the shot.
local casts = {}
local castWatch = CreateFrame("Frame")
castWatch:SetScript("OnEvent", function(_, _, _, _, spellID)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
	casts[#casts + 1] = ("%s (%s)"):format(tostring(name), tostring(spellID))
end)

-- The aura events on you, kept from the step's start.
local events = {}
local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", function(_, _, unit, info)
	if unit ~= "player" or type(info) ~= "table" then return end
	local e = { at = GetTime(), fight = InCombatLockdown(), info = info, before = lastSnap,
		added = type(info.addedAuras) ~= "nil", updated = type(info.updatedAuraInstanceIDs) ~= "nil",
		removed = type(info.removedAuraInstanceIDs) ~= "nil" }
	events[#events + 1] = e
end)

local function Watch(on)
	if on then
		events = {}
		watch:RegisterUnitEvent("UNIT_AURA", "player")
	else
		watch:UnregisterEvent("UNIT_AURA")
	end
end

-- Our tooltip on an icon, one way; lines shown or the error.
local function TipOn(r, label, button, method, ...)
	local t = Tip()
	t:SetOwner(button, "ANCHOR_BOTTOMLEFT")
	local ok, err = pcall(t[method], t, ...)
	local okLines, lines = pcall(t.NumLines, t)
	local shown = ok and okLines and type(lines) == "number" and lines > 0
	if shown then t:Show() else t:Hide() end
	local okText, first = pcall(function() return _G.CinematicAutoAuraTipProbeTextLeft1:GetText() end)
	r:Log(("%s: %s ok %s%s, lines %s, first line %s"):format(label, method, tostring(ok),
		ok and "" or (" (" .. tostring(err) .. ")"), okLines and tostring(lines) or "error",
		okText and (issecretvalue and issecretvalue(first) and "secret" or tostring(first)) or "error"))
	return shown
end

ns.TestKit.Define({
	name = "autoauratip",
	key = "autoAuraTipTest",
	title = "New buff tooltip without the gamepad",
	about = "can our own copy of the gamepad UI's 'new buff shows its tooltip' work with mouse and keyboard, in and out of fights",
	needs = "A buff you can put on yourself (or a mount), and a mob to fight",
	-- (Off: with it on, the game's own copy runs and the question is moot; the
	-- user's first run, 2026-11-30, had it on from padclose.)
	gamepad = false,
	files = { "Dev/AutoAuraTipTest.lua" },
	context = function()
		return ("gamepad UI %s, GamepadShowAutoAuraTooltip %s, BuffFrame queue %s"):format(tostring(PadUI()),
			tostring(GetCVar and GetCVar("GamepadShowAutoAuraTooltip")),
			type(_G.BuffFrame and _G.BuffFrame.auraTooltipQueue))
	end,
	steps = {
		{ key = "start", title = "the game's side", run = function(r)
			r:Probe("gamepad UI on", PadUI)
			r:Probe("CVar GamepadShowAutoAuraTooltip", GetCVar, "GamepadShowAutoAuraTooltip")
			r:Probe("CVar default", function() return GetCVarDefault and GetCVarDefault("GamepadShowAutoAuraTooltip") end)
			r:Log("BuffFrame.auraTooltipQueue: " .. type(_G.BuffFrame and _G.BuffFrame.auraTooltipQueue)
				.. " (nil = the game's copy is off: it's made at load only with the gamepad UI on)")
			r:Log("BuffFrameTooltip: " .. type(_G.BuffFrameTooltip) .. ", ExternalDefensivesFrame: "
				.. type(_G.ExternalDefensivesFrame))
			r:Log(("icons now: %d"):format(#Icons()))
			r:Verdict(_G.BuffFrame ~= nil and _G.DebuffFrame ~= nil, "BuffFrame and DebuffFrame are there")
		end },
		{ key = "calm", title = "out of a fight: a new buff, our tooltip on it", run = function(r)
			Snap()
			local snapper = CreateFrame("Frame")
			snapper:SetScript("OnUpdate", Snap)
			Watch(true)
			local found
			r:WaitFor("Out of a fight, put a buff you don't have yet on yourself (any spell, food, or mount up)", {
				check = function()
					for _, e in ipairs(events) do
						if not e.fight and e.added then found = e return true end
					end
				end })
			snapper:SetScript("OnUpdate", nil)
			Watch(false)
			r:Sleep(0.2) -- (the game's icons update on the same event)
			local list = found.info.addedAuras
			r:Probe("count of added auras", function() return #list end)
			local id, harmful = list[1] and list[1].auraInstanceID, list[1] and list[1].isHarmful
			r:Log(("first added: aura id %s, harmful %s, name %s"):format(tostring(id), tostring(harmful),
				tostring(list[1] and list[1].name)))
			local icon
			for _, it in ipairs(Icons()) do
				if it.info.auraInstanceID == id then icon = it end
			end
			r:Verdict(icon ~= nil, "its icon found on the " .. (icon and (icon.harmful and "debuff" or "buff") or "?") .. " frame")
			if not icon then return end
			-- Is the new aura always the highest index on its frame? (In a fight
			-- that's the only plain way to pick it.)
			local top = Highest(icon.harmful)
			r:Log(("new aura's index %s; highest index on its frame %s; auras before %d, after %d"):format(
				tostring(icon.info.index), tostring(top and top.info.index),
				icon.harmful and found.before.debuffs or found.before.buffs,
				icon.harmful and Counts().debuffs or Counts().buffs))
			r:Verdict(top == icon, "the new aura is the highest index on its frame")
			local shown = TipOn(r, "calm, by aura id", icon.button, "SetUnitAuraByAuraInstanceID", "player", id)
			r:Shot("calm: our tooltip on the new buff", { behind = { Tip(), icon.button } })
			r:Verdict(shown, "our own tooltip shows the new buff out of a fight")
			Tip():Hide()
		end },
		{ key = "fight", title = "in a fight: a new aura, which icon, our tooltip on it", run = function(r)
			Snap()
			local snapper = CreateFrame("Frame")
			snapper:SetScript("OnUpdate", Snap)
			Watch(true)
			casts = {}
			castWatch:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
			local found
			r:WaitFor("Start a fight, then gain a buff you don't have yet (cast one on yourself), or a debuff from the mob", {
				check = function()
					for _, e in ipairs(events) do
						if e.fight and e.added then found = e return true end
					end
				end })
			snapper:SetScript("OnUpdate", nil)
			Watch(false)
			castWatch:UnregisterEvent("UNIT_SPELLCAST_SUCCEEDED")
			r:Sleep(0.2)
			r:Log(("fight event: added %s, updated %s, removed %s; your casts this step: %s"):format(tostring(found.added),
				tostring(found.updated), tostring(found.removed), #casts > 0 and table.concat(casts, ", ") or "none"))
			-- (Run 3 settled: #addedAuras and its aura ids error in fights, and
			-- SetUnitAuraByAuraInstanceID errors "secret while tainted"; by
			-- index works. Not tried again.)
			local before, after = found.before, Counts()
			r:Log(("auras before the event: %d buffs, %d debuffs; after: %d buffs, %d debuffs"):format(
				before.buffs, before.debuffs, after.buffs, after.debuffs))
			local harmful = after.debuffs > before.debuffs and after.buffs <= before.buffs
			local grew = harmful and (after.debuffs > before.debuffs) or (after.buffs > before.buffs)
			r:Verdict(grew, ("one frame grew: the %s frame"):format(harmful and "debuff" or "buff"))
			local icon = Highest(harmful)
			if not icon then r:Skip("no icon with a plain index on that frame") return end
			r:Log(("picked: the highest index on the %s frame, %d"):format(harmful and "debuff" or "buff", icon.info.index))
			local byIndex = TipOn(r, "fight, highest index", icon.button, "SetUnitAura", "player", icon.info.index,
				harmful and "HARMFUL" or "HELPFUL")
			r:Shot("fight: our tooltip on the highest index (should be the buff you cast: "
				.. (casts[#casts] or "none") .. ")", { behind = { Tip(), icon.button } })
			r:Verdict(byIndex, "our tooltip by index in a fight")
			r:Sleep(1)
			Tip():Hide()
		end },
	},
})

-- /cine debug gametextmove: can the game's own floating combat text about
-- you be moved with the Shoulder Cam, kept exactly as the game draws it?
-- (The user, 2026-12-09: "make combat text on you default exactly as the
-- games but just move it with the shoulder cam".) WoW Forever only.
--
-- What we knew before it: each of the game's texts has a secret place
-- (rule forever.region.adjustpointsoffset-secret); moving them one by one
-- broke the game's own code in a dungeon (CombatText.lua:364, 2026-11-19); the
-- old global COMBAT_TEXT_LOCATIONS is gone. Not tried: the CombatText frame's
-- own place table, CombatText.textLocations (Blizzard_CombatText's
-- CombatTextMixin: AddMessage starts each text at textLocations.startX,
-- StandardScroll moves it toward endX; both 0, the middle). Its SetPoint takes
-- secret numbers only from untouched code (apidocs: SecretArguments =
-- AllowedWhenUntainted), so our write may taint the game's next SetPoint.
-- Steps:
--   1 read   hands off: the game's combat text as it is (its frame, place
--            table and whether it's still the game's own, motion CVar,
--            constants, font, WorldFrame), the console's combat text CVars
--            and commands (context line), your Shoulder Cam slide
--   2 move   textLocations.startX and endX set to your slide (250 if the
--            camera isn't over your shoulder), then YOUR TURN: a short fight
--            (or heal yourself). Each message the game draws: its text's
--            place secret or not. A shot after the first; the game's errors
--            in its combat text code counted (PASS: it drew, moved, no error)
--   3 back   the table set back to 0; a /reload (button) clears what our
--            write left on it
--   (2 and 3: answered, q8506, left out of plain runs.)
--   4 mirror YOUR TURN: a short fight, healing yourself once. Each message
--            the game draws gets a copy made the game's way (see mirror
--            below), 150 to the right. Logged: whether the game's crit,
--            stagger, scroll and color reach us plain, its new text's fields,
--            the twin's bottom (the start height), drawn in a fight, errors.
--            Shots at 0.15 and 1.4 s after the first message and after one in
--            the fight, for the pixel check (Tools/tests/self-text-mirror.md)
-- Into CinematicDB.gameTextMoveTestLog. Dev copy only.
local _, ns = ...

local WANT = 4 -- messages the move step waits for (or 25 s after the first)

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function Show(v)
	if Secret(v) then return "secret" end
	if type(v) == "number" then return ("%.1f"):format(v) end
	return tostring(v)
end
-- Still the game's own (untouched by an addon), or not.
local function Own(t, key)
	if type(t) ~= "table" or not issecurevariable then return "?" end
	local ok, secure, by = pcall(issecurevariable, t, key)
	if not ok then return "?" end
	return secure and "game's" or ("touched by " .. tostring(by))
end
-- The game's errors from its own combat text code since a snapshot.
local function GameErrors(before)
	local lines = {}
	for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
		local grew = entry.count - (before[entry] or 0)
		local where = tostring(entry.stack) .. " " .. tostring(entry.message)
		if grew > 0 and where:find("CombatText", 1, true) then
			local at = tostring(entry.stack):match("(CombatText[%w]*%.lua%]?:%d+)") or "?"
			lines[#lines + 1] = ("x%d at %s: %s"):format(grew, at, tostring(entry.message):sub(1, 160))
		end
	end
	return lines
end

-- Counts the game's messages and reads the newest text's place (a hook after
-- its AddMessage: nothing of the game's is written).
local seen = { count = 0, secretPlace = 0, plainPlace = 0, firstAt = nil, notes = {} }
local hooked = false
local function Hook()
	if hooked or not (_G.CombatText and _G.CombatText.AddMessage) then return hooked end
	hooked = true
	hooksecurefunc(_G.CombatText, "AddMessage", function(frame)
		seen.count = seen.count + 1
		seen.firstAt = seen.firstAt or GetTime()
		local list = frame.activeFontStrings
		local text = type(list) == "table" and list[#list]
		if not text then return end
		local okB, bottom = pcall(text.GetBottom, text)
		local okP, _, _, _, x, y = pcall(text.GetPoint, text, 1)
		local secret = Secret(bottom) or Secret(x) or Secret(y)
		if secret then seen.secretPlace = seen.secretPlace + 1 else seen.plainPlace = seen.plainPlace + 1 end
		if #seen.notes < 6 then
			seen.notes[#seen.notes + 1] = ("#%d bottom %s (%s), point x %s y %s (%s), startX %s (%s), in a fight %s"):format(
				seen.count, okB and Show(bottom) or "err", okB and "read" or tostring(bottom),
				okP and Show(x) or "err", okP and Show(y) or "err", okP and "read" or "err",
				Show(text.startX), Own(text, "startX"), tostring(InCombatLockdown()))
		end
	end)
	return true
end

local state = {}

-- The mirror (2026-12-09, the user's plan: the game's text exactly, only the
-- Shoulder Cam's shift added; Tools/tests/self-text-mirror.md). A prototype
-- of what Text on You would draw: for each message the game draws (a hook
-- after its AddMessage: nothing of the game's written), a text of ours made
-- with the game's own calls (CombatTextFont, SetTextHeight 25 / crit 30,
-- TOP pinned to WorldFrame's BOTTOM) from the game's own values (its new
-- text's startX, endY, xDir, isCrit and scroll, its live textLocations), and
-- moved each frame by the game's own CombatTextUtil scroll. Only its start
-- height is ours: the game's is its new text's GetBottom (secret), so a
-- plain twin made the same way is measured. Drawn MIRROR_SHIFT to the right,
-- so the shots show both: a script then measures them (top, height, climb).
local MIRROR_SHIFT = 150
local mirror = { on = false, active = {}, pool = {}, msgs = {}, errors = {}, kinds = {} }
local function MirrorErr(what, err)
	mirror.errors[what] = (mirror.errors[what] or 0) + 1
	mirror.firstErr = mirror.firstErr or (what .. ": " .. tostring(err))
end
-- Its frame: as the game's CombatText (parent UIParent, its strata and level).
local function MirrorFrame()
	if mirror.frame then return mirror.frame end
	local game = _G.CombatText
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(10, 10)
	frame:SetPoint("CENTER")
	pcall(frame.SetFrameStrata, frame, game:GetFrameStrata())
	pcall(frame.SetFrameLevel, frame, game:GetFrameLevel() + 1)
	mirror.frame = frame
	mirror.twin = frame:CreateFontString(nil, "BACKGROUND")
	mirror.twin:SetAlpha(0)
	return frame
end
-- The start height the game would pick (its AddMessage, CombatText.lua:355-391):
-- its new text's bottom (the twin's here) under the lowest one up.
local function MirrorStart(game, crit)
	local twin, loc = mirror.twin, game.textLocations
	twin:ClearAllPoints()
	twin:SetFontObject(_G.CombatTextFont)
	twin:SetPoint("TOP", WorldFrame, "BOTTOM", loc.startX, loc.startY)
	twin:SetText("+46")
	local bottom = twin:GetBottom()
	if mirror.twinBottom == nil then
		mirror.twinBottom = bottom
		mirror.twinHeight = twin:GetStringHeight()
		mirror.twinSecret = Secret(bottom)
	end
	if Secret(bottom) or type(bottom) ~= "number" then return nil end
	local lowest = bottom
	local spacing, most = game.textSpacing, game.textOffsetMax
	if loc.startY < loc.endY then
		for _, v in ipairs(mirror.active) do
			if lowest >= v.yPos - 16 - spacing then lowest = v.yPos - 16 - spacing end
		end
		if lowest < loc.startY - most then lowest = crit and bottom or (loc.startY - most) end
	else
		lowest = twin:GetTop()
		for _, v in ipairs(mirror.active) do
			if lowest <= v.yPos + 16 + spacing then lowest = v.yPos + 16 + spacing end
		end
		if lowest > loc.startY + most then lowest = crit and twin:GetTop() or (loc.startY + most) end
	end
	return lowest
end
local function MirrorAdd(game, message, scrollFunction, r, g, b, displayType, isStaggered)
	local list = game.activeFontStrings
	local theirs = type(list) == "table" and list[#list]
	local n = #mirror.msgs + 1
	-- What reaches us, secret or not (the plan's first question).
	if n <= 12 then
		mirror.msgs[n] = ("#%d %s | args: words %s, scroll %s, color %s %s %s, display %s, staggered %s | theirs: startX %s, endY %s, xDir %s, isCrit %s, scroll %s, startY %s | in a fight %s, kind %s"):format(
			n, ("%.2f"):format(GetTime() - (mirror.firstAt or GetTime())), Secret(message) and "secret" or "plain",
			scrollFunction == _G.CombatTextUtil.StandardScroll and "Standard" or scrollFunction == _G.CombatTextUtil.FountainScroll
				and "Fountain" or Show(scrollFunction), Show(r), Show(g), Show(b), Show(displayType), Show(isStaggered),
			theirs and Show(theirs.startX) or "-", theirs and Show(theirs.endY) or "-", theirs and Show(theirs.xDir) or "-",
			theirs and Show(theirs.isCrit) or "-", theirs and (theirs.scrollFunction == _G.CombatTextUtil.StandardScroll and "Standard"
				or theirs.scrollFunction == _G.CombatTextUtil.FountainScroll and "Fountain" or Show(theirs.scrollFunction)) or "-",
			theirs and Show(theirs.startY) or "-", tostring(InCombatLockdown()), tostring(mirror.lastKind))
	else
		mirror.msgs[n] = true
	end
	mirror.firstAt = mirror.firstAt or GetTime()
	if InCombatLockdown() then mirror.inFight = (mirror.inFight or 0) + 1 end
	mirror.lastAt = GetTime()
	if Secret(displayType) or Secret(isStaggered) or Secret(scrollFunction) or Secret(r) or Secret(g) or Secret(b) then
		mirror.secretArgs = (mirror.secretArgs or 0) + 1
	end
	if not theirs or Secret(theirs.startX) or Secret(theirs.endY) or Secret(theirs.xDir) then
		mirror.skipped = (mirror.skipped or 0) + 1
		return
	end
	local crit = theirs.isCrit and true or false
	local lowest = MirrorStart(game, crit)
	if not lowest then
		mirror.skipped = (mirror.skipped or 0) + 1
		return
	end
	local C = _G.CombatTextConstants
	local fs = table.remove(mirror.pool) or mirror.frame:CreateFontString(nil, "BACKGROUND")
	fs:SetFontObject(_G.CombatTextFont)
	fs:SetText(message)
	fs:SetTextColor(r, g, b)
	fs:SetTextHeight(crit and C.CriticalHitMinHeight or C.MessageHeight)
	fs.scrollTime, fs.isCrit, fs.scrollFunction = 0, crit or nil, theirs.scrollFunction
	fs.startX, fs.startY, fs.yPos, fs.endY, fs.xDir = theirs.startX, lowest, lowest, theirs.endY, theirs.xDir
	-- (Crits: the game's own endY is its start, read from theirs, plain.)
	fs:ClearAllPoints()
	fs:SetPoint("TOP", WorldFrame, "BOTTOM", fs.startX + MIRROR_SHIFT, lowest)
	fs:SetAlpha(1)
	fs:Show()
	mirror.active[#mirror.active + 1] = fs
	mirror.drawn = (mirror.drawn or 0) + 1
	if InCombatLockdown() then mirror.drawnInFight = (mirror.drawnInFight or 0) + 1 end
end
-- Each frame, as the game's OnUpdate (CombatText.lua:297-328).
local function MirrorUpdate(_, elapsed)
	local game, C = _G.CombatText, _G.CombatTextConstants
	for index = #mirror.active, 1, -1 do
		local v = mirror.active[index]
		if v.scrollTime >= C.MessageScrollSpeed then
			v:Hide()
			table.remove(mirror.active, index)
			mirror.pool[#mirror.pool + 1] = v
		else
			v.scrollTime = v.scrollTime + elapsed
			local ok, err = pcall(function()
				local x, y = v.scrollFunction(game, v)
				v.yPos = y
				v:SetPoint("TOP", WorldFrame, "BOTTOM", x + MIRROR_SHIFT, y)
				if v.scrollTime >= C.MessageFadeOutTime then
					v:SetAlpha(math.max(0, 1 - (v.scrollTime - C.MessageFadeOutTime) / (C.MessageScrollSpeed - C.MessageFadeOutTime)))
				end
				if v.isCrit then
					if v.scrollTime <= C.CriticalHitScaleTime then
						v:SetTextHeight(math.floor(C.CriticalHitMinHeight + (C.CriticalHitMaxHeight - C.CriticalHitMinHeight)
							* v.scrollTime / C.CriticalHitScaleTime))
					elseif v.scrollTime <= C.CriticalHitShrinkTime then
						v:SetTextHeight(math.floor(C.CriticalHitMaxHeight - (C.CriticalHitMaxHeight - C.CriticalHitMinHeight)
							* (v.scrollTime - C.CriticalHitScaleTime) / (C.CriticalHitShrinkTime - C.CriticalHitScaleTime)))
					else
						v.isCrit = nil
					end
				end
			end)
			if not ok then MirrorErr("update", err) end
		end
	end
end
local mirrorHooked = false
local function MirrorHook()
	if mirrorHooked then return true end
	local game = _G.CombatText
	if not (game and game.AddMessage and _G.CombatTextUtil and _G.CombatTextConstants and _G.CombatTextFont) then return false end
	mirrorHooked = true
	MirrorFrame():SetScript("OnUpdate", MirrorUpdate)
	hooksecurefunc(game, "AddMessage", function(frame, ...)
		if not mirror.on then return end
		local ok, err = pcall(MirrorAdd, frame, ...)
		if not ok then MirrorErr("add", err) end
	end)
	-- (The kind each message was drawn for, for the log: ours after the game's.)
	local kinds = CreateFrame("Frame")
	kinds:RegisterEvent("COMBAT_TEXT_UPDATE")
	kinds:SetScript("OnEvent", function(_, _, kind) mirror.lastKind = Secret(kind) and "secret" or kind end)
	return true
end

ns.TestKit.Define({
	name = "gametextmove",
	key = "gameTextMoveTest",
	title = "Game's combat text moved",
	about = "can the game's own combat text about you be moved (its place table) without breaking it",
	needs = "WoW Forever: a mob to fight for a few seconds (or heal yourself)",
	settings = { "selfTextBy", "shoulderCamFollowCombatText" },
	cvars = { "enableFloatingCombatText", "floatingCombatTextFloatMode_v2", "floatingCombatTextCombatDamage_v2" },
	consoleWords = { "floatingcombat", "combattext" },
	context = function()
		return ("Text on You %s, by %s; Shoulder Cam %s"):format(tostring(ns.db.selfTextStyle),
			tostring(ns.db.selfTextBy), tostring(ns.db.shoulderCam))
	end,
	steps = {
		{ key = "read", title = "the game's combat text as it is", seconds = 3, handsOff = true, run = function(r)
			if ns.isRetail then return r:Abort("WoW Forever only (Text on You)") end
			-- The game's text shown as it is: ours off, Shoulder Cam's own follow off.
			r:Set("selfTextBy", "game")
			r:Set("shoulderCamFollowCombatText", false)
			if ns.RefreshSelfTextStyle then ns.RefreshSelfTextStyle() end
			local frame = _G.CombatText
			r:Require(frame ~= nil, "the game's CombatText frame is there (Blizzard_CombatText loaded)")
			if not frame then return end
			r:Verdict(C_CVar.GetCVarBool("enableFloatingCombatText"),
				"the game's floating combat text is on (Options > Combat)")
			r:Log(("frame: shown %s, visible %s, alpha %s, parent %s, scale %s"):format(tostring(frame:IsShown()),
				tostring(frame:IsVisible()), Show(frame:GetAlpha()), tostring(frame:GetParent() and frame:GetParent():GetName()),
				Show(frame:GetEffectiveScale())))
			r:Log(("methods: AddMessage %s, UpdateDisplayedMessages %s, OnUpdate script %s, active texts %s"):format(
				type(frame.AddMessage), type(frame.UpdateDisplayedMessages), type(frame:GetScript("OnUpdate")),
				type(frame.activeFontStrings) == "table" and #frame.activeFontStrings or "none"))
			local loc = frame.textLocations
			r:Verdict(type(loc) == "table", "its place table textLocations is there: " .. type(loc))
			if type(loc) == "table" then
				for _, key in ipairs({ "startX", "startY", "endX", "endY" }) do
					r:Log(("textLocations.%s = %s (%s)"):format(key, Show(loc[key]), Own(loc, key)))
				end
				r:Log("textLocations itself: " .. Own(frame, "textLocations"))
			end
			r:Log(("scale x %s y %s, spacing %s, most offset %s, side step %s, scroll: %s"):format(Show(frame.textScaleX),
				Show(frame.textScaleY), Show(frame.textSpacing), Show(frame.textOffsetMax), Show(frame.textOffsetAdjustment),
				frame.scrollFunction == (_G.CombatTextUtil and _G.CombatTextUtil.StandardScroll) and "Standard"
				or frame.scrollFunction == (_G.CombatTextUtil and _G.CombatTextUtil.FountainScroll) and "Fountain" or "other"))
			local c = _G.CombatTextConstants
			if type(c) == "table" then
				r:Log(("constants: lines %s, scroll %s s, fade from %s s, height %s, crit %s-%s (%s/%s s), stagger %s"):format(
					Show(c.NumCombatTextLines), Show(c.MessageScrollSpeed), Show(c.MessageFadeOutTime), Show(c.MessageHeight),
					Show(c.CriticalHitMinHeight), Show(c.CriticalHitMaxHeight), Show(c.CriticalHitScaleTime),
					Show(c.CriticalHitShrinkTime), Show(c.StaggerRange)))
			else
				r:Log("constants: CombatTextConstants missing")
			end
			if _G.CombatTextFont then
				local file, size, flags = _G.CombatTextFont:GetFont()
				r:Log(("font: %s size %s flags %s, shadow %s,%s"):format(tostring(file), Show(size), tostring(flags),
					Show(select(1, _G.CombatTextFont:GetShadowOffset())), Show(select(2, _G.CombatTextFont:GetShadowOffset()))))
			end
			r:Probe("WorldFrame:GetBottom()", WorldFrame.GetBottom, WorldFrame)
			r:Probe("WorldFrame:GetWidth()", WorldFrame.GetWidth, WorldFrame)
			r:Probe("UIParent:GetWidth()", UIParent.GetWidth, UIParent)
			local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
			r:Log(("Shoulder Cam slide now: %s UI units (Shoulder Cam %s)"):format(Show(shift), tostring(ns.db.shoulderCam)))
			r:Pass("read")
		end },
		-- (Answered: the write taints AddMessage, CombatText.lua:364 x8 and no text
		-- drawn, rule forever.combattext.place-table-taints. Left out of plain runs.)
		{ key = "move", title = "the place table moved, then a short fight",
			proven = "q8506: the write taints the game's AddMessage (CombatText.lua:364)", run = function(r)
			local frame = _G.CombatText
			local loc = frame and frame.textLocations
			if type(loc) ~= "table" then return r:Skip("no place table to move (step 1)") end
			r:Require(Hook(), "a hook after the game's AddMessage (counts its messages)")
			local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
			if math.abs(shift) < 40 then shift = 250 end
			state.was = { startX = loc.startX, endX = loc.endX }
			local before = ns.TestKit.ErrorSnapshot()
			-- The write: only the two numbers, on the game's own table.
			loc.startX, loc.endX = shift, shift
			r:Log(("startX = endX = %s; now %s / %s"):format(Show(shift), Own(loc, "startX"), Own(loc, "endX")))
			seen.count, seen.secretPlace, seen.plainPlace, seen.firstAt, seen.notes = 0, 0, 0, nil, {}
			r:WaitFor(("Fight a mob for a few seconds (or heal yourself).\nThe game's combat text should show %s of the middle."):format(
				shift > 0 and "RIGHT" or "LEFT"), { check = function() return seen.count > 0 and "first message" end })
			r:Sleep(0.5)
			r:Shot("the game's text, moved?")
			r:WaitFor(nil, { check = function()
				return (seen.count >= WANT or GetTime() - seen.firstAt > 25) and ("messages " .. seen.count)
			end, handsOff = true })
			r:Sleep(2.2) -- (the last one's 1.9 s climb, every OnUpdate in it)
			r:Shot("after the fight's messages")
			for _, note in ipairs(seen.notes) do r:Log(note) end
			r:Log(("messages %d: place secret %d, plain %d; in a fight now %s"):format(seen.count, seen.secretPlace,
				seen.plainPlace, tostring(InCombatLockdown())))
			local errors = GameErrors(before)
			for _, line in ipairs(errors) do r:Log("game error: " .. line) end
			state.errors = #errors
			r:Verdict(seen.count > 0, "the game drew its messages: " .. seen.count)
			r:Verdict(#errors == 0, #errors .. " errors in the game's combat text code (PASS: none)")
		end },
		{ key = "back", title = "the place table back", proven = "q8506: only after the move step (left out with it)",
			run = function(r)
			local loc = _G.CombatText and _G.CombatText.textLocations
			if type(loc) == "table" and state.was then
				loc.startX, loc.endX = state.was.startX or 0, state.was.endX or 0
				r:Log(("back to %s / %s (still touched by us till a /reload: %s)"):format(Show(loc.startX), Show(loc.endX),
					Own(loc, "startX")))
			end
			r:WaitFor("A /reload clears what the test left on the game's combat text.",
				{ buttons = { { kind = "reload" } } })
		end },
		{ key = "mirror", title = "the mirror: ours beside the game's, made its way", run = function(r)
			if ns.isRetail then return r:Abort("WoW Forever only (Text on You)") end
			-- The game's text shown as it is: Text on You's own copy off.
			r:Set("selfTextBy", "game")
			r:Set("shoulderCamFollowCombatText", false)
			if ns.RefreshSelfTextStyle then ns.RefreshSelfTextStyle() end
			r:Require(MirrorHook(), "the mirror hooked on the game's AddMessage (CombatText, its scroll, constants, font there)")
			local game = _G.CombatText
			r:Log(("game frame: strata %s level %s, alpha %s; WorldFrame protected %s, anchoring restricted %s"):format(
				tostring(game:GetFrameStrata()), tostring(game:GetFrameLevel()), Show(game:GetAlpha()),
				tostring(WorldFrame:IsProtected()), tostring(WorldFrame.IsAnchoringRestricted and WorldFrame:IsAnchoringRestricted())))
			local before = ns.TestKit.ErrorSnapshot()
			mirror.active, mirror.msgs, mirror.errors = {}, {}, {}
			mirror.firstAt, mirror.lastAt, mirror.firstErr, mirror.twinBottom = nil, nil, nil, nil
			mirror.drawn, mirror.drawnInFight, mirror.inFight, mirror.skipped, mirror.secretArgs = 0, 0, 0, 0, 0
			mirror.on = true
			local function ShotAt(from, at, label)
				local wait = from + at - GetTime()
				if wait > 0 then r:Sleep(wait) end
				r:Log(("shot %.2f s after its message"):format(GetTime() - from))
				r:Shot(label, { before = 0 })
			end
			r:WaitFor("Fight a mob for a few seconds, and heal yourself once during it.\n"
				.. "A copy of each combat text shows 150 to the right of the game's.",
				{ check = function() return mirror.firstAt and "first message" end })
			local first = mirror.firstAt
			ShotAt(first, 0.15, "mirror: the first message, 0.15 s (ours 150 right)")
			ShotAt(first, 1.4, "mirror: the first message, 1.4 s")
			-- A message in the fight, the same two shots.
			local seenUpTo = mirror.lastAt
			r:WaitFor("Keep fighting (heal yourself once if you haven't).", { check = function()
				return mirror.lastAt ~= seenUpTo and InCombatLockdown() and "a message in the fight"
			end })
			local inFight = mirror.lastAt
			ShotAt(inFight, 0.15, "mirror: in the fight, 0.15 s")
			ShotAt(inFight, 1.4, "mirror: in the fight, 1.4 s")
			r:WaitFor(nil, { check = function()
				return (#mirror.msgs >= 8 or GetTime() - first > 40) and ("messages " .. #mirror.msgs)
			end })
			r:Sleep(2)
			mirror.on = false
			for _, line in ipairs(mirror.msgs) do if type(line) == "string" then r:Log(line) end end
			r:Log(("twin (our plain stand-in for the game's new text): bottom %s, height %s, start %s -> drop %s"):format(
				Show(mirror.twinBottom), Show(mirror.twinHeight), Show(game.textLocations.startY),
				(type(mirror.twinBottom) == "number" and not mirror.twinSecret)
					and ("%.1f"):format(game.textLocations.startY - mirror.twinBottom) or "?"))
			r:Log(("messages %d (%d in a fight); ours drawn %d (%d in a fight), skipped %d; mirror errors: add %d, update %d%s"):format(
				#mirror.msgs, mirror.inFight, mirror.drawn, mirror.drawnInFight, mirror.skipped, mirror.errors.add or 0,
				mirror.errors.update or 0, mirror.firstErr and (" (first: " .. mirror.firstErr:sub(1, 160) .. ")") or ""))
			local errors = GameErrors(before)
			for _, line in ipairs(errors) do r:Log("game error: " .. line) end
			r:Verdict(mirror.secretArgs == 0, ("the game's crit, stagger, scroll and color reach us plain: %d message(s) with a secret one"):format(
				mirror.secretArgs))
			r:Verdict(mirror.skipped == 0, ("its new text's startX, endY, xDir read plain: %d skipped"):format(mirror.skipped))
			r:Verdict(type(mirror.twinBottom) == "number" and not mirror.twinSecret, "the twin's bottom reads plain: "
				.. Show(mirror.twinBottom))
			r:Verdict(mirror.drawnInFight > 0, ("ours pinned to WorldFrame drew in a fight: %d"):format(mirror.drawnInFight))
			r:Verdict(not mirror.firstErr, "no errors in the mirror: " .. tostring(mirror.firstErr))
			r:Verdict(#errors == 0, #errors .. " errors in the game's combat text code (PASS: none)")
			for _, fs in ipairs(mirror.active) do fs:Hide() end
		end },
	},
})

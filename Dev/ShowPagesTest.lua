-- /cine debug showpages: the Interface pages' lines (UI/ShowKit.lua and its pages; offline: showpagesmatrix.lua,
-- showrowmatrix.lua) in the real settings. Hands off:
--   1 pages    every page opened for the first time (timed), then each line opened: what's in it on
--              screen, nothing over anything; a shot of the first one opened
--   2 nothing  opening all that saved nothing
--   3 answers  the Player frame's line set to Never, Always and back with CineMode on: its frame goes and comes
--   4 names    the old pages' names (/cine find, favorites, links) open their line
--   5 bubbles  the game's own two chat bubble options are yours again: none kept by us
--   6 fixes    what run 1's shots showed: the minimap picture's ground, no bare spell numbers, Tooltips and
--              Cursor turned on, a found chip's glow over it
--   7 powers   each resource's own line (UI/PersonalResources.lua): "over" by the game's own hidden numbers, squares over
--              plain twins of the right answer; the lines, the "now" arrow and the picture's moment, shots
--   8 spend    one fight: your player frame gone at rest, up while you have some Rage or Maelstrom (or your mana or
--              energy isn't back), gone again after; a shot a second
--   9 buttons  the three buttons under every picture (UI/ShowPicture.lua) clicked through all 18 mixes: each says its
--              choice, holds its words, stays put, never past the picture; a shot of a dungeon fight, the open world, low
--              health's own button, Cursor's camera mode; what a click costs; nothing saved
--   10 cursor  the Cursor page (2026-12-26): on in a profile but never turned on by you is off; one click turns it on; its
--              cameras, a rule, icons, More; its picture timed for one turn and what it costs
--   11 bodies  Nameplates & Names (2026-12-27): its list and its three bodies in the real art, each kind's, a click on one;
--              what they cost; the NPCs that could stand there, side by side
--   12 distance  its picture's fourth button, while Distance is open (2026-12-27): the bodies smaller with each step, a pick
--              stands them there, all whole again once it's shut; what a click costs
--   13 gnoll   its gnoll's moves at rest side by side, in its first frame and in the page's own: no head cut, its feet on the line
--   14 horde   the friendly people a Horde character sees (2026-12-27), on any character: who could stand there side by side,
--              by number and by display, their names as the game has them; then Nameplates & Names, Controls and Name Style
--   15 nevermet  after run q602f: NPCs the game hasn't met come by themselves (ns.AskForModel), timed; the Horde
--              friend in the usual frame and the page's; the page as Horde
--   16 who     the list beside each person (2026-12-27): each side's NPCs by name and title, the page with some picked, the list
--   17 whofit  its words, one too long for its place ("Professions" was cut in run 15), other languages' longest
--   18 wheel   Unit Frames and Personal Resources with a limit's arrow up (B243, fixed 2026-12-27): the range and the bar plain, the
--              wheel moves the page; the same with the arrow counted in the page's size again (the bar's own guard), and on a sample
--   19 nearline  "Enemies, any distance" (2026-12-29; offline: nearbymovematrix.lua): no line at Any, "Enemies within 20 yd" once
--              picked, there and back changes nothing; a When choice clicked moves its own button and picks no target
--   20 nearplate  your one act: target a red mob. Its real nameplate in CineMode and the picture say the same: kept by the
--              nearby line with Target on Never, gone with both off (the control), up by its kind's line (offline: headstargetmatrix.lua)
--   21 tipparts  Tooltips' Parts, a view of its own (2026-12-29; offline: tooltippartsmatrix.lua): its rows, its title's
--              wait, the picture playing the wait, a pick, a row of several; what making it and pointing cost
-- Into CinematicDB.showPagesTestLog. Dev copy only.
local _, ns = ...
local Steps, S = ns.TestSteps, ns.ShowRow

local PAGES = { "HUD:units", "HUD:prd", "HUD:party", "HUD:bars", "Gamepad", "HUD:buffs", "HUD:swingtimer", "HUD:chat", "HUD:minimap",
	"HUD:quests", "HUD:combat", "HUD:interface", "Nameplates", "Mouseover groups", "Tooltips", "Cursor Hide" }
-- (Settings only: what has a default, and the rows' own lists. Not what was last open, traces or logs.)
local LISTS = { cineShow = true, frameRules = true, rowFollow = true, rowWas = true, rowHiddenAlpha = true, combatShow = true, calmShow = true,
	quietShow = true, camShow = true, enemyShow = true, friendlyShow = true, worldShow = true, cityShow = true, instanceShow = true,
	bgShow = true, groupShow = true, hoverGroups = true, savedCVars = true }
local function IsSetting(key) return LISTS[key] or ns.DEFAULTS[key] ~= nil end
local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end
local function Diff(a, b, path, out)
	for k, v in pairs(a) do
		if type(v) == "table" and type(b[k]) == "table" then Diff(v, b[k], path .. tostring(k) .. "|", out)
		elseif v ~= b[k] then out[#out + 1] = path .. tostring(k) end
	end
	for k in pairs(b) do if a[k] == nil then out[#out + 1] = path .. tostring(k) end end
	return out
end
-- (Only what the Interface pages could have written: their own settings.)
local function Settings()
	local out = {}
	for key, value in pairs(ns.db) do if IsSetting(key) and type(value) ~= "function" then out[key] = Copy(value) end end
	return out
end
local function Drawn(name)
	for _, entry in ipairs(ns.managed or {}) do if entry.name == name then return entry.alpha end end
	return nil
end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.03 end
local state = {}

-- Nameplates & Names' enemy lines, each set here so it's put back: everyone's nameplate on Never, Always for those named.
local ENEMY_KINDS = { "Enemies", "EnemyMinions", "EnemyNPCs", "EnemyMinor", "NeutralNPCs", "NeutralMinor", "NearbyEnemies", "YourTarget", "YourMouseover",
	"QuestMobs" }
local PLATE_TICKS = { "plateAlways", "plateGroup", "plateCombat", "plateCombatPvP", "plateCinematic", "plateInCities", "plateInInstances", "plateInPvP",
	"plateInBGs", "plateTargetEnemy", "plateTargetFriendly" }
local function EnemyPlatesOn(r, on, from)
	for _, kind in ipairs(ENEMY_KINDS) do
		for _, tick in ipairs(PLATE_TICKS) do
			if ns.DEFAULTS[tick .. kind] ~= nil then r:Set(tick .. kind, tick == "plateAlways" and on[kind] or false) end
		end
	end
	r:Set("plateNearWasPlayers", from or false)
	r:Set("plateNearWasMobs", from or false)
	ns.BumpSettings()
end
local function NoEnemyRules(r)
	local rules = Copy(ns.db.frameRules or {})
	for _, kind in ipairs(ENEMY_KINDS) do rules["plate:" .. kind] = nil end
	r:Set("frameRules", rules)
end
Steps.DefineNeed("redTarget", {
	ask = "Target a red mob that isn't attacking you, its nameplate in sight. Then stand still",
	read = function(_, info)
		info.has = ns.Flag(UnitExists("target")) and ns.Flag(UnitCanAttack("player", "target")) and not ns.Flag(UnitIsPlayer("target")) or false
		local reaction = info.has and Steps.Num(UnitReaction("target", "player"))
		info.red = reaction and reaction <= 3 and UnitClassification("target") ~= "minus" and not ns.Flag(UnitIsDead("target")) or false
		info.plate = info.red and C_NamePlate.GetNamePlateForUnit("target") ~= nil
		return info.plate and not InCombatLockdown()
	end,
	line = function(info)
		return info.plate and (InCombatLockdown() and "a red mob, but you're in a fight" or "a red mob with a nameplate")
			or info.red and "a red mob, no nameplate yet: a bit closer" or info.has and "that one isn't a red mob" or "no enemy targeted"
	end,
})

-- Each page opened (timed), then its lines one by one, a shot of the first, or of the line named. Returns how many, the slowest.
local function Walk(r, pages)
	local slowest, made = 0, 0
	for _, name in ipairs(pages) do
		local start = debugprofilestop()
		ns.OpenOptions(name)
		local call = debugprofilestop() - start
		r:Sleep(0.8)
		local P = ns.showPages and ns.showPages[name]
		if not P then
			r:Log(name .. ": not on this client")
		else
			made = made + 1
			slowest = math.max(slowest, call)
			r:Verdict(ns.PageOnScreen(name), ("%s: on screen, its first open %.0f ms"):format(name, call))
			local bad, opened, shot = {}, 0, false
			for id, line in pairs(P.lineOf) do
				if line:IsShown() and line.sub then
					P.Open(line, true)
					r:Sleep(0.1)
					opened = opened + 1
					local hits = line.sub.host:IsVisible() and r:Overlaps(line.sub.host, P.content) or { "its body isn't shown" }
					if #hits > 0 then bad[#bad + 1] = tostring(id) .. ": " .. table.concat(hits, "; ", 1, math.min(2, #hits)) end
					if not shot and (not pages[name] or pages[name] == id) then
						shot = true
						r:Sleep(0.4)
						r:Shot(("%s, %s open"):format(name, tostring(id)), { behind = SettingsPanel })
						r:Sleep(1)
					end
				end
			end
			r:Verdict(#bad == 0, ("%s: %d lines opened, nothing over them%s"):format(name, opened,
				#bad > 0 and (" (" .. table.concat(bad, " / ", 1, math.min(5, #bad)) .. ")") or ""))
		end
	end
	return made, slowest
end

-- The arrows on a line's sliders that are up: how many of how many.
local function Arrows(frame, out)
	out = out or { up = 0, all = 0 }
	local now = rawget(frame, "now")
	if type(now) == "table" and now.arrow then
		out.all = out.all + 1
		if now:IsVisible() and now.arrow:IsShown() then out.up = out.up + 1 end
	end
	for _, child in ipairs({ frame:GetChildren() }) do Arrows(child, out) end
	return out
end
-- Squares the game sets the opacity of, each over a plain one at what it should be.
local squares
local function Squares(show, cases)
	if not squares then
		squares = CreateFrame("Frame", nil, UIParent)
		squares:SetFrameStrata("FULLSCREEN_DIALOG")
		squares:SetPoint("CENTER", 0, 120)
		local back = squares:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0, 0, 0, 1)
		for i, case in ipairs(cases) do
			for row = 0, 1 do
				local box = CreateFrame("Frame", nil, squares)
				box:SetSize(60, 40)
				box:SetPoint("TOPLEFT", 20 + (i - 1) * 150, -30 - row * 50)
				local art = box:CreateTexture()
				art:SetAllPoints()
				if row == 0 then art:SetColorTexture(0.2, 0.7, 1) else art:SetColorTexture(1, 0.8, 0.2) end
				if row == 0 then squares[i] = box else box:SetAlpha(case.want) end
			end
			local words = squares:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			words:SetPoint("TOPLEFT", 20 + (i - 1) * 150, -10)
			words:SetText(case.name)
		end
		squares:SetSize(20 + #cases * 150, 130)
	end
	squares:SetShown(show)
	for i, case in ipairs(show and cases or {}) do ns.SetThresholdSecretAlpha(squares[i], case.spec) end
end
local POWER_SETTINGS = { "prHealthPlayer", "prHealthPlayerCalm", "prHealthPlayerAlways", "prHealthPlayerLinkCalm", "prHealthPlayerLinkAlways",
	"prPowerPlayer", "prPowerPlayerCalm", "prPowerPlayerAlways", "prPowerPlayerLinkCalm", "prPowerPlayerLinkAlways" }
local function OwnPowers(r)
	for _, list in ipairs({ "cineShow", "frameRules", "rowFollow", "rowWas", "rowHiddenAlpha", "prOwn" }) do r:Set(list, Copy(ns.db[list] or {})) end
	for _, key in ipairs(POWER_SETTINGS) do r:Set(key, ns.db[key]) end
	for _, key in ipairs({ "personalResources", "portraitWhenNotFull", "showInUnits", "handleFrames" }) do r:Set(key, true) end
end

ns.TestKit.Define({
	name = "showpages",
	key = "showPagesTest",
	title = "Interface pages",
	about = "Every Interface page and line opens clean and saves nothing; a line's answer moves its frame; old names still lead there",
	needs = "Out of a fight, not in an instance",
	gamepad = false,
	files = { "Options.lua", "Skin.lua", "Frames.lua", "UI/CardKit.lua", "UI/ShowRow.lua", "UI/ShowKit.lua", "UI/ShowPicture.lua", "UI/ShowScenes.lua",
		"UI/ShowPages.lua", "UI/ShowPagesMore.lua", "UI/ShowHeads.lua", "UI/ShowMouse.lua", "UI/Bubbles.lua", "UI/Chat.lua", "UI/PersonalResources.lua" },
	putBack = function(extra)
		if extra and extra.cursorAccepted ~= nil then
			CinematicDB.cursorHideAccepted = extra.cursorAccepted or nil
			ns.ApplyCursorHide()
			return "the Cursor page as you had it"
		end
	end,
	settings = { "cineShow", "frameRules", "rowFollow", "rowWas", "rowHiddenAlpha", "hiddenAlpha", "mouseover", "showInUnits", "portraitWhenNotFull",
		"handleFrames", "handlePlates", "handleNames" },
	steps = {
		{ key = "pages", title = "every page, every line", handsOff = true, seconds = 110, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			-- (Off, a page shows only its way to turn it on.)
			for _, key in ipairs({ "handleTooltips", "cursorHide", "mouseover" }) do r:Set(key, true) end
			state.before = Settings()
			local made, slowest = Walk(r, PAGES)
			r:Verdict(made >= 13, "pages made: " .. made)
			r:Verdict(slowest < 300, ("the slowest first open: %.0f ms"):format(slowest))
			ns.TestKit.CloseSettings()
		end },
		{ key = "nothing", title = "opening saved nothing", handsOff = true, seconds = 3, run = function(r)
			if not state.before then return r:Skip("needs step 1") end
			local moved = Diff(state.before, Settings(), "", {})
			r:Verdict(#moved == 0, "settings written by opening every line: " .. (#moved == 0 and "none" or table.concat(moved, ", ", 1, math.min(12, #moved))))
		end },
		{ key = "answers", title = "the Player frame's line moves its frame", handsOff = true, seconds = 20, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, list in ipairs({ "cineShow", "frameRules", "rowFollow", "rowWas", "rowHiddenAlpha" }) do r:Set(list, Copy(ns.db[list] or {})) end
			r:Set("showInUnits", true) r:Set("handleFrames", true) r:Set("hiddenAlpha", 0) r:Set("mouseover", false) r:Set("portraitWhenNotFull", false)
			ns.db.rowHiddenAlpha.player = nil
			ns.OpenOptions("HUD:units")
			r:Sleep(0.8)
			local P = ns.showPages["HUD:units"]
			local row = P.rowOf.player
			local was = S.Says(row)
			P.Open(P.lineOf.player, true)
			S.SetNever(row)
			P.kit.Refresh()
			r:Sleep(0.5)
			r:Verdict(P.lineOf.player.value:GetText() == ns.L["Never"], "Never: the line says " .. tostring(P.lineOf.player.value:GetText()))
			r:Shot("the Player frame on Never: gone from the picture", { behind = SettingsPanel })
			r:Sleep(1)
			ns.TestKit.CloseSettings()
			Steps.Cine(r, true)
			r:Sleep(3)
			r:Verdict(Near(Drawn("PlayerFrame"), 0), "Never, CineMode on: the frame is hidden: " .. tostring(Drawn("PlayerFrame")))
			S.SetAlways(row)
			r:Sleep(3)
			r:Verdict(Near(Drawn("PlayerFrame"), 1), "Always: the frame is up: " .. tostring(Drawn("PlayerFrame")))
			Steps.Cine(r, false)
			r:Log("the line said before: " .. tostring(was))
		end },
		{ key = "names", title = "the old names", handsOff = true, seconds = 25, run = function(r)
			for _, name in ipairs({ "PRD Keep Up", "Group Reveal", "Minimap", "Quest tracker", "Chat", "Timers", "Buffs/debuffs", "Info bars",
				"Error Messages", "Plate Icons" }) do
				ns.OpenOptionsAt(name)
				r:Sleep(0.8)
				local page = ns.ShowPageOfOld(name)
				local P = ns.showPages[page]
				r:Verdict(ns.PageOnScreen(page) and P and P.OpenNow() ~= nil, ("%s: %s, a line open"):format(name, tostring(page)))
			end
			for _, id in ipairs({ "chatUntilWhisperRead", "row:minimapclock", "nameServiceInn", "row:plate:PartCastBar" }) do
				local entry = ns.FindEntryOf(id)
				if entry then
					ns.FindSetting(id)
					r:Sleep(1.5)
					local spot = ns.FindEntryOf(id).edges.top
					r:Verdict(spot and ns.Flag(spot:IsVisible()) or false, "/cine find " .. id .. " shows it")
					r:Shot("/cine find " .. id, { behind = SettingsPanel })
					r:Sleep(1)
				else
					r:Log(id .. ": not on this client")
				end
			end
			ns.TestKit.CloseSettings()
		end },
		{ key = "bubbles", title = "your own chat bubble options", handsOff = true, seconds = 2, run = function(r)
			for _, cvar in ipairs({ "chatBubbles", "chatBubblesParty" }) do
				r:Verdict(ns.db.savedCVars[cvar] == nil, ("%s: yours, %s, none kept by us"):format(cvar, tostring(GetCVar(cvar))))
			end
		end },
		{ key = "fixes", title = "what run 1's shots showed", handsOff = true, seconds = 25, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handleTooltips", "cursorHide" }) do r:Set(key, true) end
			Walk(r, { "HUD:minimap", "HUD:buffs", "Tooltips", "Cursor Hide", ["HUD:minimap"] = "minimap", ["HUD:buffs"] = "newbuff" })
			for _, id in ipairs({ "nameServiceInn", "row:plate:PartCastBar" }) do
				-- (Once the find has settled, up to 3 s on a first open: 1.5 s looked before the glow was up, qeed4.)
				local before = ns.findSettledAt
				ns.FindSetting(id)
				for _ = 1, 50 do
					if ns.findSettledAt ~= before then break end
					r:Sleep(0.1)
				end
				local entry = ns.FindEntryOf(id)
				local glow, spot = entry.page.canvas.searchGlow, entry.edges.top
				r:Verdict(glow and glow:IsVisible() and glow:GetFrameLevel() > spot:GetFrameLevel(), id .. ": its glow is over it")
				r:Shot("/cine find " .. id .. ", glowing", { behind = SettingsPanel })
				r:Sleep(1)
			end
			ns.TestKit.CloseSettings()
		end },
		{ key = "powers", title = "each resource's own line", handsOff = true, seconds = 25, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			local token, kind = ns.MainPower()
			r:Log(("your power: %s (%s), %s of %s; curves ready %s"):format(tostring(token), tostring(kind), Steps.Show(UnitPower("player")),
				Steps.Show(UnitPowerMax("player")), tostring(ns.ManaCurveReady())))
			local rests = ns.EMPTY_AT_REST[token]
			-- (At rest: a full bar is over everything, an empty one over nothing.)
			local want = rests and 0 or 1
			local cases = { { name = "over 0%", want = want, spec = { powerType = kind, share = ns.PR_NOT_FULL, powerOver = true } },
				{ name = "over 60%", want = want, spec = { powerType = kind, share = 0.4, powerOver = true } },
				{ name = "under 50%", want = 1 - want, spec = { powerType = kind, share = 0.5 } },
				{ name = "both", want = 1, spec = { powerType = kind, share = ns.PR_NOT_FULL, powerOver = true, secondType = kind, secondShare = 0.5 } } }
			Squares(true, cases)
			r:Sleep(0.5)
			r:Verdict(ns.lowManaSecretError == nil, "the game took every curve: " .. tostring(ns.lowManaSecretError))
			r:Shot("blue squares (the game's answer) like the yellow ones under them")
			r:Sleep(1)
			Squares(false)
			OwnPowers(r)
			ns.OpenOptions("HUD:units")
			r:Sleep(0.8)
			local P = ns.showPages["HUD:units"]
			local row = P.rowOf.player
			P.Open(P.lineOf.player, true)
			r:Sleep(0.5)
			r:Log("the line says: " .. tostring(P.lineOf.player.value:GetText()))
			for _, limit in ipairs(row.limits) do
				if limit.res and limit.need() then
					local out, fight, after = S.Limit(limit)
					r:Log(("%s: out %.3f, fight %.3f, after %.3f, counts now %s"):format(limit.under, out, fight, after,
						tostring(ns.PowerCountsNow(ns.db, limit.base, limit.res))))
				end
			end
			r:Shot("the Player frame's resources, as yours are", { behind = SettingsPanel })
			r:Sleep(1)
			for _, limit in ipairs(row.limits) do
				if limit.res == token then S.SetLimit(limit, "out", limit.over and S.ToShare(0.3) or 0.7) end
			end
			P.resNow = token
			P.SetMoment("res")
			P.kit.Refresh()
			r:Sleep(0.5)
			local arrows = Arrows(P.lineOf.player.sub.host)
			r:Verdict(arrows.up >= 1 and arrows.up < arrows.all, ("%d of %d arrows up: only on what decides now"):format(arrows.up, arrows.all))
			r:Shot("yours at 30% or 70%: gold where it shows, the arrow at what you have", { behind = SettingsPanel })
			r:Sleep(1)
			ns.TestKit.CloseSettings()
		end },
		{ key = "spend", title = "one fight: the frame while you have some", seconds = 60, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first" })
			local token = ns.MainPower()
			local over = ns.EMPTY_AT_REST[token]
			OwnPowers(r)
			r:Set("hiddenAlpha", 0) r:Set("mouseover", false)
			local db = ns.db
			db.rowHiddenAlpha.player = nil
			local row = { key = "player", fold = "portraitWhenNotFull" }
			S.SetNever(row)
			for _, part in ipairs({ "", "Calm", "Always" }) do db["prHealthPlayer" .. part] = 0 end
			ns.PowerRowOff(db, "prPowerPlayer")
			local share = over and ns.PR_NOT_FULL or 0.95
			for col = 1, 3 do ns.SetPowerLine(db, "prPowerPlayer", token, col, share) end
			ns.BumpSettings()
			local entry
			for _, each in ipairs(ns.managed) do if each.name == "PlayerFrame" then entry = each end end
			local function Say(when)
				local spec = entry.manaSecret
				r:Log(("%s: %s %s, fade %s, the game's curve %s, kept up %s"):format(when, tostring(token), Steps.Show(UnitPower("player")), Steps.Show(entry.alpha),
					spec and ("on %s at %s%s"):format(tostring(spec.powerType), tostring(spec.share), spec.powerOver and " over" or "") or "none",
					tostring(ns.KeepYourFrameUp("portraitWhenNotFull", entry, false, InCombatLockdown()))))
			end
			if not Steps.Cine(r, true) then return end
			-- (A druid at 81% mana was "at rest": the frame was rightly up. The number's hidden, so you say when it's full. q4420.)
			if not over then r:WaitFor(("Wait till your %s is full, in the form you're in"):format(ns.PowerName(token)), { buttons = { "It's full" } }) end
			r:Sleep(2)
			Say("at rest")
			r:Shot("at rest: no player frame")
			r:Sleep(1)
			local name = ns.PowerName(token)
			if not Steps.Need(r, "fight", { ask = over and ("Hit any mob till you have some %s, then finish it"):format(name)
				or ("Fight any mob, using up some %s"):format(name) }) then return r:Skip("no fight") end
			r:Sleep(5)
			Say("5 s into the fight")
			r:Shot("in the fight, some " .. name .. ": the player frame is up")
			Steps.Need(r, "outOfFight", { ask = "Finish the fight, then stand still" })
			for second = 1, 20 do
				Say(second .. " s after")
				if second <= 4 or second % 4 == 0 then r:Shot(second .. " s after the fight") end
				r:Sleep(1)
			end
			r:Verdict(ns.lowManaSecretError == nil, "the game took every curve: " .. tostring(ns.lowManaSecretError))
			Steps.Cine(r, false)
		end },
		{ key = "buttons", title = "the three buttons under the picture", handsOff = true, seconds = 45, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handleTooltips", "cursorHide", "mouseover" }) do r:Set(key, true) end
			local before = Settings()
			local function Shot(P, words)
				P.kit.Refresh()
				r:Sleep(0.5)
				r:Shot(words, { behind = SettingsPanel })
				r:Sleep(1)
			end
			local worst, tried = 0, 0
			for _, name in ipairs(PAGES) do
				ns.OpenOptions(name)
				r:Sleep(0.8)
				local P = ns.showPages and ns.showPages[name]
				local pic = P and P.pic
				if pic then
					tried = tried + 1
					local bad, wide = {}, {}
					P.SetMoment("combat")
					P.Paint()
					for at, pill in ipairs(pic.choose) do wide[at] = pill:GetWidth() end
					for mix = 0, 17 do
						local want = { math.floor(mix / 9) + 1, math.floor(mix / 3) % 3 + 1, mix % 3 + 1 }
						for at, pill in ipairs(pic.choose) do
							local up = 0
							for i, text in ipairs(pill.words) do
								if text:IsShown() then
									up = up + 1
									if i ~= want[at] then bad[#bad + 1] = ("mix %d: button %d says %s"):format(mix, at, tostring(text:GetText())) end
									if text:GetStringWidth() > pill:GetWidth() - 8 then bad[#bad + 1] = tostring(text:GetText()) .. " is wider than its button" end
								end
							end
							if up ~= 1 then bad[#bad + 1] = ("mix %d: button %d has %d texts"):format(mix, at, up) end
							if math.abs(pill:GetWidth() - wide[at]) > 0.5 then bad[#bad + 1] = ("mix %d: button %d changed its width"):format(mix, at) end
						end
						local start = debugprofilestop()
						pic.choose[3]:Click()
						if mix % 3 == 2 then pic.choose[2]:Click() end
						if mix % 9 == 8 then pic.choose[1]:Click() end
						worst = math.max(worst, debugprofilestop() - start)
					end
					local left, right = pic.choose[1]:GetLeft() * pic.choose[1]:GetEffectiveScale(), 0
					for _, pill in ipairs({ pic.choose[3], pic.own[1] }) do right = math.max(right, pill:GetRight() * pill:GetEffectiveScale()) end
					local scale = pic.frame:GetEffectiveScale()
					if left < pic.frame:GetLeft() * scale or right > pic.frame:GetRight() * scale then bad[#bad + 1] = "past the picture" end
					r:Verdict(#bad == 0, ("%s: 18 mixes%s"):format(name, #bad > 0 and (": " .. table.concat(bad, " / ", 1, math.min(4, #bad))) or ""))
					if name == "HUD:units" then
						P.SetMoment("instance")
						pic.choose[2]:Click()
						pic.choose[1]:Click()
						Shot(P, "Unit Frames, a dungeon fight with an enemy targeted")
						P.SetMoment("combat")
						Shot(P, "Unit Frames, an open world fight")
						P.SetMoment("world")
						Shot(P, "Unit Frames, calm in the open world: the same place behind")
						P.SetMoment("low")
						Shot(P, "Unit Frames, Low health beside the three")
						r:Verdict(pic.extra:IsVisible(), "Low health has its button")
						pic.choose[1]:Click()
						r:Verdict(not pic.extra:IsShown(), "and it's gone at the next click")
					elseif name == "Cursor Hide" then
						r:Verdict(not pic.bar:IsShown(), "Cursor: one moment, no buttons under it")
					elseif name == "HUD:party" or name == "Nameplates" or name == "Tooltips" then
						P.SetMoment("instance")
						pic.choose[1]:Click()
						Shot(P, name .. ", a dungeon fight")
					end
				end
			end
			r:Verdict(tried >= 13, "pages with the buttons: " .. tried)
			r:Verdict(worst < 16, ("the slowest click: %.1f ms"):format(worst))
			local moved = Diff(before, Settings(), "", {})
			r:Verdict(#moved == 0, "settings written: " .. (#moved == 0 and "none" or table.concat(moved, ", ", 1, math.min(12, #moved))))
			ns.TestKit.CloseSettings()
		end },
		{ key = "cursor", title = "the Cursor page: one click on, no warning", handsOff = true, seconds = 40, run = function(r)
			local ROW, L = "cursor:hide", ns.L
			r:Keep("cursorAccepted", CinematicDB.cursorHideAccepted == true)
			for key, value in pairs({ mouseover = true, cursorHide = true, cursorHideAlways = false, cursorReplaceIcon = false,
				cursorHideIcon = ns.DEFAULTS.cursorHideIcon, cursorHideDelay = 3 }) do r:Set(key, value) end
			local rules = Copy(ns.db.frameRules or {})
			rules[ROW] = ns.RULE_DEFAULTS[ROW]
			r:Set("frameRules", rules)
			CinematicDB.cursorHideAccepted = nil
			ns.ApplyCursorHide()
			ns.OpenOptions("Cursor Hide")
			r:Sleep(1)
			local P = ns.showPages["Cursor Hide"]
			local function Shot(words)
				P.kit.Refresh()
				r:Sleep(0.4)
				r:Shot(words, { behind = SettingsPanel })
				r:Sleep(1)
			end
			local switch = P.content.pageSwitch
			if not r:Verdict(ns.PageOnScreen("Cursor Hide") and switch and switch:IsVisible(), "the page is on screen, its switch too") then return end
			r:Verdict(switch.on == false and not ns.CursorHideDriverOn(), "on in the profile, never turned on by you: off, nothing runs")
			r:Verdict(P.pictureFrame:GetEffectiveAlpha() > 0.9, "off: its picture bright")
			-- (The window, not the page's canvas: the tag is in the top line, over the canvas. q725f.)
			local over = r:Overlaps(P.tag, SettingsPanel)
			r:Verdict(#over == 0 and P.tag:GetLeft() >= switch:GetRight(), "the tag beside the switch, over: " .. (#over == 0 and "nothing" or table.concat(over, ", ")))
			Shot("Cursor, never turned on")
			switch:Click()
			r:Sleep(0.2)
			r:Verdict(switch.on == true and CinematicDB.cursorHideAccepted == true and P.On(), "one click: on, remembered")
			local where = P.lineOf[ROW]
			P.Open(where, true)
			Shot("Cursor, Hides in")
			for _, chip in ipairs(where.cameras.chips) do if chip.how.text == L["Fish"] then chip:Click() end end
			r:Verdict(ns.db.frameRules[ROW] == "cam_flight or cam_idle or cam_vista or cam_fish", "Fish added: " .. tostring(ns.db.frameRules[ROW]))
			ns.db.frameRules[ROW] = "cam_flight and not combat"
			P.Layout()
			r:Verdict(where.said:IsVisible() and not where.cameras:IsVisible(), "a rule shows in the chips' place")
			Shot("Cursor, a rule")
			where.said.off:Click()
			r:Verdict(ns.db.frameRules[ROW] == ns.RULE_DEFAULTS[ROW] and where.cameras:IsVisible(), "its x: the cameras again")
			P.Open(P.lineOf.swap, true)
			r:Sleep(0.3)
			local line, blank = P.controls.cursorHideIcon, 0
			for _, button in ipairs(line.buttons) do
				if button:IsShown() and button.path and not button.icon:GetTexture() then blank = blank + 1 end
			end
			r:Verdict(blank == 0 and line.buttons[1]:IsVisible(), "every icon has its picture")
			line.buttons[3]:Click()
			r:Verdict(ns.db.cursorReplaceIcon == true and ns.db.cursorHideIcon == line.buttons[3].path, "an icon picked: " .. tostring(ns.db.cursorHideIcon))
			r:Verdict(ns.CursorHideDriverOn(), "and it runs: your cursor is that icon now")
			Shot("Cursor, Icon, another picked")
			P.moreOpen = true
			P.Layout()
			P.tag:GetScript("OnEnter")(P.tag)
			Shot("Cursor, More and the tag's tip")
			P.tag:GetScript("OnLeave")(P.tag)
			-- The picture, a whole turn of it as it plays: there, still, gone after 3 s, back.
			local story, start, still, gone, back = P.cursorStory, GetTime(), nil, nil, nil
			story.Set(0)
			while GetTime() - start < 8.4 do
				local alpha, says, now = story.art:GetAlpha(), story.pill.text:GetText(), GetTime() - start
				if says == L["Mouse still"] and not still then still = now end
				if alpha < 0.01 and not gone then gone = now end
				if gone and alpha > 0.99 and not back then back = now end
				r:Sleep(0.05)
			end
			r:Verdict(still and gone and math.abs(gone - still - 3.3) < 0.4, ("the picture: still at %s, gone at %s"):format(tostring(still), tostring(gone)))
			r:Verdict(back and back - gone < 2.6, "and back at " .. tostring(back))
			local before = debugprofilestop()
			for i = 1, 1000 do story.Set(i % 7) end
			local cost = (debugprofilestop() - before) / 1000
			r:Verdict(cost < 0.05, ("the picture costs %.4f ms a frame"):format(cost))
			ns.TestKit.CloseSettings()
			r:Sleep(0.2)
			local x = story.pill.text:GetText()
			r:Verdict(not story.pill:IsVisible(), "shut: nothing of it runs (" .. tostring(x) .. ")")
		end },
		{ key = "distance", title = "Nameplates & Names: how far off they stand", handsOff = true, seconds = 25, run = function(r)
			-- The picture's fourth button, while Distance is open (2026-12-27; who drops out when: platesclearer.lua). In game:
			-- the bodies really get smaller with each step, stand on their shade, and come back whole.
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handlePlates", "handleNames" }) do r:Set(key, true) end
			for _, key in ipairs({ "plateNearYards", "plateWithinFriendly", "plateWithinNPCs" }) do r:Set(key, 0) end
			-- (A distance picked moves these too, ns.KindsIntoNearby: set here, so they're put back.)
			r:Set("plateAlwaysNearbyEnemies", false)
			for _, key in ipairs({ "plateAlwaysEnemies", "plateAlwaysEnemyNPCs", "plateNearWasPlayers", "plateNearWasMobs" }) do r:Set(key, true) end
			ns.OpenOptions("Nameplates")
			r:Sleep(1.2)
			local P = ns.showPages.Nameplates
			local page = P.page
			if not r:Verdict(ns.PageOnScreen("Nameplates") and P.pictureFrame:GetEffectiveAlpha() > 0.9, "the page is on screen, its picture bright") then return end
			for _, card in ipairs(P.cards) do card.open = nil end
			P.Layout()
			P.SetMoment("combat")
			P.Paint()
			r:Verdict(not (P.pic.stepper and P.pic.stepper:IsShown()), "Distance shut: three buttons")
			P.OpenLine("render")
			r:Sleep(0.5)
			local pill = P.pic.stepper
			if not r:Verdict(pill ~= nil and pill:IsVisible(), "Distance open: a fourth button") then return end
			local function Said() for _, text in ipairs(pill.words) do if text:IsShown() then return text:GetText() end end end
			local function Shot(words)
				P.kit.Refresh()
				r:Sleep(0.6)
				r:Shot("Distance, " .. words, { behind = SettingsPanel })
				r:Sleep(1)
			end
			-- (Its shape too: lower alone, run q596f passed with every head cut off.)
			local function Shape(model) return (Steps.Num(model:GetWidth()) or 0) / math.max(1, Steps.Num(model:GetHeight()) or 1) end
			local shapes = {}
			for key, f in pairs(page.crowd) do for _, model in pairs(f.figures) do if model:IsShown() then shapes[key] = Shape(model) end end end
			local function Tall() return Steps.Num(page.crowd.Enemy.figures.foe:GetHeight()) or 0 end
			local first = Tall()
			r:Verdict(Said() == ns.L["Any"], "it starts at Any: " .. Steps.Show(Said()))
			Shot("open, at Any")
			local last, slowest = first, 0
			for i = 2, #pill.words do
				local before = debugprofilestop()
				pill:Click()
				slowest = math.max(slowest, debugprofilestop() - before)
				local tall = Tall()
				r:Verdict(i == 2 and tall == last or i > 2 and tall < last, ("%s: the body %.0f high, %.0f before"):format(Steps.Show(Said()), tall, last))
				last = tall
				for key, f in pairs(page.crowd) do
					local loaded = false
					for _, model in pairs(f.figures) do
						if model:IsVisible() and model:GetModelFileID() then
							loaded = true
							if math.abs(Shape(model) - shapes[key]) > 0.02 then
								r:Verdict(false, ("%s's frame changed shape at %s: %.2f, was %.2f (its head is cut)"):format(key, Steps.Show(Said()), Shape(model), shapes[key]))
							end
						end
					end
					if not loaded then r:Verdict(false, key .. "'s body is gone at " .. Steps.Show(Said())) end
				end
				if i == 5 or i == #pill.words then Shot("at " .. Steps.Show(Said())) end
			end
			r:Verdict(slowest < 8, ("a click takes %.2f ms at most"):format(slowest))
			local left, right = P.pic.choose[1]:GetLeft(), pill:GetRight()
			r:Verdict(left * pill:GetEffectiveScale() >= P.pictureFrame:GetLeft() * P.pictureFrame:GetEffectiveScale()
				and right * pill:GetEffectiveScale() <= P.pictureFrame:GetRight() * P.pictureFrame:GetEffectiveScale(), "four buttons fit the picture")
			-- A pick: the people there, nobody targeted; one step on, the enemy's nameplate goes.
			for _, chip in ipairs(P.controls.plateNearYards.chips) do if chip.words:GetText() == ns.L["%d yd"]:format(20) then chip:Click() end end
			r:Verdict(ns.db.plateNearYards == 20 and Said() == ns.L["%d yd"]:format(20) and P.pic.now[2] == 3, "20 yd picked: they stand there, nobody targeted")
			Shot("Enemy 20 yd picked")
			P.Open(P.lineOf.render, false)
			r:Sleep(0.3)
			r:Verdict(not pill:IsVisible() and Tall() == first, "Distance shut: the button gone, the bodies whole again")
			ns.TestKit.CloseSettings()
		end },
		{ key = "gnoll", title = "Nameplates & Names: the gnoll standing up tall", handsOff = true, seconds = 12, run = function(r)
			-- (2026-12-27, q00a9: one shot caught its head cut off. Its moves at rest, each asked for by number, so no waiting for one.)
			local foe = ns.SHOW_BODIES.foe
			local strip = CreateFrame("Frame", nil, UIParent)
			strip:SetFrameStrata("FULLSCREEN_DIALOG")
			strip:SetPoint("CENTER")
			strip:SetSize(6 * 130, 320)
			local back = strip:CreateTexture(nil, "BACKGROUND")
			back:SetAllPoints()
			back:SetColorTexture(0.08, 0.1, 0.09, 1)
			local tight = {}
			for key, value in pairs(foe) do tight[key] = value end
			tight.w, tight.h, tight.mid = nil, 86, nil -- (its frame till 2026-12-27)
			local models = {}
			for row, how in ipairs({ tight, foe }) do
				for move = 0, 5 do
					local cell = CreateFrame("Frame", nil, strip)
					cell:SetSize(130, 150)
					cell:SetPoint("TOPLEFT", move * 130, -(row - 1) * 160)
					local model = ns.ShowBody(cell, how, 16)
					models[#models + 1] = { model, move }
					local ground = cell:CreateTexture(nil, "ARTWORK")
					ground:SetColorTexture(1, 0.82, 0, 0.5)
					ground:SetSize(110, 1)
					ground:SetPoint("BOTTOM", 0, 16)
					local top = CreateFrame("Frame", nil, cell)
					top:SetAllPoints()
					top:SetFrameLevel(model:GetFrameLevel() + 3)
					local name = top:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
					name:SetText((row == 1 and "tight " or "room ") .. move)
					name:SetPoint("BOTTOM", 0, foe.high + 21) -- (where its name stands)
				end
			end
			r:Sleep(1)
			for _, each in ipairs(models) do
				r:Verdict(each[1]:GetModelFileID() ~= nil, "a gnoll loaded, move " .. each[2])
			end
			for _, wait in ipairs({ 0.5, 1.5, 2.5 }) do
				for _, each in ipairs(models) do each[1]:SetAnimation(0, each[2]) end
				r:Sleep(wait)
				r:Shot(("the gnoll's moves, %.1f s in: tight over room"):format(wait))
				r:Sleep(1)
			end
			strip:Hide()
		end },
		{ key = "horde", title = "The previews as a Horde character sees them", handsOff = true, seconds = 35, run = function(r)
			-- (Who's shown for whom: hordepeople.lua. In game: who loads, how big, clear of their name.)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handlePlates", "handleNames" }) do r:Set(key, true) end
			r:Set("nameServiceShow", "name")
			-- 1. Friends first, then innkeepers: each as the page draws it, on a ground line, under its name's real height.
			local list = { 3403, 3353, 3344, 3352, 6018, 3032, 3060, 3324, 6929, 6746, 6741 }
			local FRIENDS = 8
			local strip = CreateFrame("Frame", nil, UIParent)
			strip:SetFrameStrata("FULLSCREEN_DIALOG")
			strip:SetPoint("CENTER")
			strip:SetSize(#list * 130, 320)
			local back = strip:CreateTexture(nil, "BACKGROUND")
			back:SetAllPoints()
			back:SetColorTexture(0.08, 0.1, 0.09, 1)
			local function Cell(i, row, set)
				local how = ns.SHOW_BODIES[i <= FRIENDS and "hordeFriend" or "hordeNpc"]
				local cell = CreateFrame("Frame", nil, strip)
				cell:SetSize(130, 150)
				cell:SetPoint("TOPLEFT", (i - 1) * 130, -(row - 1) * 160)
				local model = ns.ShowBody(cell, { h = how.h, w = how.w, mid = how.mid, set = set }, 16)
				local ground = cell:CreateTexture(nil, "ARTWORK")
				ground:SetColorTexture(1, 0.82, 0, 0.5)
				ground:SetSize(110, 1)
				ground:SetPoint("BOTTOM", 0, 16)
				local top = CreateFrame("Frame", nil, cell)
				top:SetAllPoints()
				top:SetFrameLevel(model:GetFrameLevel() + 3)
				cell.name = top:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				cell.name:SetPoint("BOTTOM", 0, how.high + 21)
				cell.model = model
				return cell
			end
			local cells = {}
			for i, npc in ipairs(list) do
				local face = i <= FRIENDS and 0 or 0.35
				cells[i] = Cell(i, 1, function(model) model:SetCreature(npc) model:SetFacing(face) end)
				cells[i].name:SetText(npc)
			end
			local function Loaded(when)
				local out = {}
				for i, npc in ipairs(list) do if not cells[i].model:GetModelFileID() then out[#out + 1] = npc end end
				r:Log(when .. ": not loaded: " .. (#out > 0 and table.concat(out, " ") or "none"))
			end
			Loaded("at once")
			r:Sleep(1.5)
			Loaded("1.5 s later, not asked again")
			for i, npc in ipairs(list) do if not cells[i].model:GetModelFileID() then cells[i].model:SetCreature(npc) end end
			r:Sleep(1)
			Loaded("asked again")
			for i, npc in ipairs(list) do
				local model = cells[i].model
				local display = model.GetDisplayInfo and Steps.Num(model:GetDisplayInfo())
				local tip = C_TooltipInfo and C_TooltipInfo.GetHyperlink and C_TooltipInfo.GetHyperlink(("unit:Creature-0-0-0-0-%d-0000000000"):format(npc))
				local lines = {}
				for n = 1, 3 do lines[n] = Steps.Show(tip and tip.lines and tip.lines[n] and tip.lines[n].leftText) end
				r:Log(("NPC %d: model %s, display %s, %s"):format(npc, Steps.Show(model:GetModelFileID()), Steps.Show(display), table.concat(lines, " / ")))
				if display and display > 0 then
					local face = i <= FRIENDS and 0 or 0.35
					cells[i].twin = Cell(i, 2, function(twin) twin:SetDisplayInfo(display) twin:SetFacing(face) end)
					cells[i].twin.name:SetText("d " .. display)
				end
			end
			r:Sleep(1)
			r:Shot("Horde people: by number over by display")
			r:Sleep(1)
			r:Shot("Horde people, a second later")
			strip:Hide()
			-- 2. The three pages, on whichever character this is. (It ends by itself, should the run stop here.)
			local real, till = ns.HordeHere, GetTime() + 60
			ns.HordeHere = function() return GetTime() < till or real() end
			ns.OpenOptions("Nameplates")
			r:Sleep(1.2)
			local P = ns.showPages.Nameplates
			local seen = r:Verdict(ns.PageOnScreen("Nameplates") and P.pictureFrame:GetEffectiveAlpha() > 0.9, "the page is on screen, its picture bright")
			if seen then
				for _, card in ipairs(P.cards) do card.open = nil end
				P.Layout()
				P.SetMoment("combat")
				P.Paint()
				local function Shot(words)
					P.kit.Refresh()
					r:Sleep(0.8)
					for key, f in pairs(P.page.crowd) do
						for name, model in pairs(f.figures) do
							if model:IsShown() then r:Verdict(model:GetModelFileID() ~= nil, ("%s: %s's body, %s"):format(words, key, name)) end
						end
					end
					r:Shot("Nameplates as Horde, " .. words, { behind = SettingsPanel })
					r:Sleep(1)
				end
				Shot("folded")
				P.OpenLine("group")
				Shot("your group's line open")
				P.OpenLine("service")
				Shot("the service line open")
				P.OpenLine("render")
				for _ = 1, 4 do P.pic.stepper:Click() end
				Shot("at 20 yd")
				P.Open(P.lineOf.render, false)
			end
			r:Set("cameraModes", true)
			r:Set("cameraControls", true)
			r:Set("shoulderCamNoticed", true)
			ns.OpenOptions("Controls")
			r:Sleep(0.5)
			if ns.controlsPage and ns.controlsPage.TURNING_TAB then ns.controlsPage.Pick(ns.controlsPage.TURNING_TAB) end
			r:Sleep(1)
			local view = ns.controlsPage and ns.controlsPage.turning and ns.controlsPage.turning.view
			local friend = view and view.friend
			if friend and friend.model then
				friend.model:Hide() -- (drawn before, maybe: asked again as it shows)
				friend.model:Show()
				r:Sleep(1)
				r:Verdict(friend.model:IsVisible() and friend.model:GetModelFileID() ~= nil and friend.name:GetText() == ns.L[ns.SHOW_HORDE_HOST_NAME],
					"Controls: " .. Steps.Show(friend.name:GetText()) .. " stands there")
			else
				r:Fail("Controls: no picture with people")
			end
			r:Shot("Controls as Horde", { behind = SettingsPanel })
			r:Sleep(1)
			ns.OpenOptions("Name Style")
			r:Sleep(1.2)
			r:Shot("Name Style as Horde", { behind = SettingsPanel })
			r:Sleep(1)
			ns.HordeHere = real
			P.Paint()
			if friend and friend.model then friend.model:Hide() friend.model:Show() end
			ns.TestKit.CloseSettings()
		end },
		{ key = "nevermet", title = "NPCs your game hasn't met", handsOff = true,
			proven = "showpages run q31e7 (2026-12-27): 7 never met NPCs there by themselves after 0.52 s", seconds = 15, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handlePlates", "handleNames" }) do r:Set(key, true) end
			local strip = CreateFrame("Frame", nil, UIParent)
			strip:SetFrameStrata("FULLSCREEN_DIALOG")
			strip:SetPoint("CENTER")
			strip:SetSize(9 * 130, 150)
			local back = strip:CreateTexture(nil, "BACKGROUND")
			back:SetAllPoints()
			back:SetColorTexture(0.08, 0.1, 0.09, 1)
			local function Cell(i, how, words)
				local cell = CreateFrame("Frame", nil, strip)
				cell:SetSize(130, 150)
				cell:SetPoint("TOPLEFT", (i - 1) * 130, 0)
				local text = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				text:SetPoint("TOP", 0, -4)
				text:SetText(words)
				return ns.ShowBody(cell, how, 16)
			end
			-- (The friend: the usual frame, then the page's. As big, and whole in the second.)
			local friend = ns.SHOW_BODIES.hordeFriend
			Cell(1, { h = 91, set = friend.set }, "usual frame")
			Cell(2, friend, "the page's")
			-- (Each asked for as the page does, once met never new again: the first three are Name Style's, for their names.)
			local list, met, came = { 3310, 3143, 3296, 3309, 9988, 3368, 3313 }, {}, {}
			local models, from = {}, GetTime()
			for i, npc in ipairs(list) do
				models[i] = Cell(i + 2, { h = 91, set = function(model) model:SetCreature(npc) model:SetFacing(0) end }, npc)
				met[i] = models[i]:GetModelFileID() ~= nil
			end
			local function Missing()
				local missing = 0
				for i in ipairs(list) do
					if not came[i] and models[i]:GetModelFileID() then came[i] = GetTime() - from end
					if not came[i] then missing = missing + 1 end
				end
				return missing
			end
			while Missing() > 0 and GetTime() - from < 6 do r:Sleep(0.05) end
			local new = 0
			for i, npc in ipairs(list) do
				local tip = C_TooltipInfo and C_TooltipInfo.GetHyperlink and C_TooltipInfo.GetHyperlink(("unit:Creature-0-0-0-0-%d-0000000000"):format(npc))
				local function Line(n) return Steps.Show(tip and tip.lines and tip.lines[n] and tip.lines[n].leftText) end
				local words = ("NPC %d (%s / %s)"):format(npc, Line(1), Line(2))
				if met[i] then
					r:Log(words .. ": met before, there at once")
				else
					new = new + 1
					r:Verdict(came[i] ~= nil, ("%s: never met, %s"):format(words, came[i] and ("there after %.2f s by itself"):format(came[i]) or "still empty after 6 s"))
				end
			end
			r:Verdict(new > 0, new .. " of them were new to the game (none: this proves nothing)")
			r:Sleep(0.5)
			r:Shot("the friend in both frames, then the never met")
			strip:Hide()
			local real, till = ns.HordeHere, GetTime() + 20
			ns.HordeHere = function() return GetTime() < till or real() end
			ns.OpenOptions("Nameplates")
			r:Sleep(1.2)
			local P = ns.showPages.Nameplates
			if r:Verdict(ns.PageOnScreen("Nameplates") and P.pictureFrame:GetEffectiveAlpha() > 0.9, "the page is on screen, its picture bright") then
				P.SetMoment("combat")
				P.OpenLine("group")
				P.kit.Refresh()
				r:Sleep(0.8)
				r:Shot("the page as Horde", { behind = SettingsPanel })
			end
			ns.HordeHere = real
			P.Paint()
			ns.TestKit.CloseSettings()
		end },
		{ key = "who", title = "Nameplates & Names: pick who stands there", handsOff = true, seconds = 45, run = function(r)
			-- (Who's shown for each pick, and what's over them: platesclearer.lua. In game: who the NPCs are, how they stand,
			-- their words beside them, the list itself.)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handlePlates", "handleNames" }) do r:Set(key, true) end
			local strip = CreateFrame("Frame", nil, UIParent)
			strip:SetFrameStrata("FULLSCREEN_DIALOG")
			strip:SetPoint("CENTER")
			strip:SetSize(11 * 130, 480)
			local back = strip:CreateTexture(nil, "BACKGROUND")
			back:SetAllPoints()
			back:SetColorTexture(0.08, 0.1, 0.09, 1)
			local KINDS = { "npcs", "Vendor", "Repair", "Trainer", "Profession", "Flight", "Bank", "Stable", "Quest" }
			local cells = {}
			local function Cell(i, row, npc, words, want)
				local cell = CreateFrame("Frame", nil, strip)
				cell:SetSize(130, 150)
				cell:SetPoint("TOPLEFT", (i - 1) * 130, -(row - 1) * 160)
				local text = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				text:SetPoint("TOP", 0, -4)
				text:SetText(words .. " " .. npc)
				local ground = cell:CreateTexture(nil, "ARTWORK")
				ground:SetColorTexture(1, 0.82, 0, 0.5)
				ground:SetSize(want and ns.SHOW_BODIES["npc" .. npc].wide or 50, 1) -- (as wide as its ring is made for)
				ground:SetPoint("BOTTOM", 0, 16)
				local how = want and ns.SHOW_BODIES["npc" .. npc]
					or { h = 87, set = function(model) model:SetCreature(npc) model:SetFacing(0.35) end }
				cells[#cells + 1] = { npc = npc, words = words, want = want, model = ns.ShowBody(cell, how, 16) }
			end
			for row, side in ipairs({ "Alliance", "Horde" }) do
				for i, kind in ipairs(KINDS) do Cell(i, row, ns.SHOW_CAST[side][kind][1], side:sub(1, 1) .. " " .. kind, ns.SHOW_CAST[side][kind]) end
			end
			-- (Spares, should one above be someone else: a guard, repair and professions for each side, a trainer.)
			for i, npc in ipairs({ 68, 5511, 1444, 5493, 5482, 3356, 3409, 5812, 3399, 3363, 2704 }) do Cell(i, 3, npc, "spare") end
			local from = GetTime()
			local function Missing() for _, each in ipairs(cells) do if not each.model:GetModelFileID() then return true end end end
			while Missing() and GetTime() - from < 6 do r:Sleep(0.1) end
			r:Sleep(1)
			for _, each in ipairs(cells) do
				local tip = C_TooltipInfo and C_TooltipInfo.GetHyperlink and C_TooltipInfo.GetHyperlink(("unit:Creature-0-0-0-0-%d-0000000000"):format(each.npc))
				local function Line(n) return Steps.Show(tip and tip.lines and tip.lines[n] and tip.lines[n].leftText) end
				local words = ("NPC %d, %s: %s / %s"):format(each.npc, each.words, Line(1), Line(2))
				if each.want then
					-- (No NPC found with "repair" in its title: Name Style's sample one, over a weapon seller.)
					local ours = each.want[3] == nil or each.want[3] == "Repair Vendor"
					r:Verdict(each.model:GetModelFileID() ~= nil and Line(1) == each.want[2] and (ours or Line(2) == each.want[3]),
						words .. (", wanted %s / %s"):format(each.want[2], tostring(each.want[3])) .. (each.model:GetModelFileID() and "" or ", NO BODY"))
				else
					r:Log(words .. (each.model:GetModelFileID() and "" or ", no body"))
				end
			end
			r:Shot("who stands there: the Alliance's, the Horde's, spares")
			r:Sleep(1)
			strip:Hide()
			-- The page, on each side. (It ends by itself, should the run stop here.)
			local real, till, horde = ns.HordeHere, GetTime() + 60, false
			ns.HordeHere = function() if GetTime() < till then return horde end return real() end
			ns.OpenOptions("Nameplates")
			r:Sleep(1.2)
			local P = ns.showPages.Nameplates
			local page = P.page
			if not r:Verdict(ns.PageOnScreen("Nameplates") and P.pictureFrame:GetEffectiveAlpha() > 0.9, "the page is on screen, its picture bright") then
				ns.HordeHere = real
				return
			end
			for _, card in ipairs(P.cards) do card.open = nil end
			P.Layout()
			P.SetMoment("combat")
			local function Stand(side, enemy, friend, npc)
				horde = side
				page.Stand("Enemy", enemy)
				page.Stand("Friendly", friend)
				page.Stand("NPCs", npc)
				P.Paint()
				r:Sleep(1)
				local words = (side and "Horde: " or "Alliance: ") .. enemy .. ", " .. friend .. ", " .. npc
				local last
				for _, key in ipairs({ "Enemy", "Friendly", "NPCs" }) do
					local f = page.crowd[key]
					for name, model in pairs(f.figures) do if model:IsShown() then r:Verdict(model:GetModelFileID() ~= nil, words .. ": " .. name .. " is there") end end
					local scale = f.pick:GetEffectiveScale()
					local left, right = Steps.Num(f.pick:GetLeft()), Steps.Num(f.pick:GetRight())
					local edge = key == "NPCs" and Steps.Num(P.pictureFrame:GetRight())
					local ends = edge and edge * P.pictureFrame:GetEffectiveScale()
					r:Verdict(not f.label:IsTruncated() and left and right and (not last or left * scale > last) and (not ends or right * scale <= ends),
						("%s: \"%s\" whole, inside the picture"):format(words, f.label:GetText() or ""))
					last = right and right * scale
				end
				r:Shot("Nameplates, " .. words, { behind = SettingsPanel })
				r:Sleep(1)
			end
			Stand(false, ns.isRetail and "enemies" or "unflagged", "group", "service:Bank")
			Stand(false, "enemies", "friends", "service:Trainer")
			Stand(true, "enemies", "pet", "service:Flight")
			Stand(true, "critters", "self", "service:Profession")
			Stand(true, "neutral", "friends", "npcs")
			-- (B241: in a battleground, nobody picked, the friend is one of your group, green, with the nameplate they have there.)
			r:Set("plateAlwaysGroupMembers", true)
			for _, key in ipairs({ "Enemy", "Friendly", "NPCs" }) do page.Stand(key, nil) end
			P.SetMoment("combat")
			P.pic.now[3] = 3
			P.SetMoment("mix")
			P.Paint()
			r:Sleep(1)
			local over, friend = page.Over("Friendly")
			r:Verdict(P.facts.bg and P.facts.combat and friend == "group" and over == "plates",
				("a battleground fight: the friend is %s, over them %s"):format(tostring(friend), tostring(over)))
			r:Shot("Nameplates, In combat and BGs & arenas", { behind = SettingsPanel })
			r:Sleep(1)
			-- (The list, as a click opens it.)
			local pick = page.crowd.NPCs.pick
			pick:Click()
			r:Sleep(0.4)
			local manager = Menu and Menu.GetManager and Menu.GetManager()
			local menu = manager and manager.GetOpenMenu and manager:GetOpenMenu()
			r:Verdict(menu ~= nil and menu:IsShown(), "a click on the words opens the list")
			r:Shot("the NPCs' list open", { behind = SettingsPanel })
			r:Sleep(1)
			if manager and manager.CloseMenus then manager:CloseMenus() end
			ns.HordeHere = real
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			r:Verdict(page.Chosen("NPCs") == "service:Inn" and page.stands.Enemy == nil, "the page closed: as at first")
		end },
		{ key = "whofit", title = "Nameplates & Names: long words beside a person", handsOff = true, seconds = 15, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handlePlates", "handleNames", "nameServiceRepair", "nameServiceProfession" }) do r:Set(key, true) end
			local real, till, horde = ns.HordeHere, GetTime() + 40, true
			ns.HordeHere = function() if GetTime() < till then return horde end return real() end
			ns.OpenOptions("Nameplates")
			r:Sleep(1.2)
			local P = ns.showPages.Nameplates
			local page = P.page
			if not r:Verdict(ns.PageOnScreen("Nameplates") and P.pictureFrame:GetEffectiveAlpha() > 0.9, "the page is on screen, its picture bright") then
				ns.HordeHere = real
				return
			end
			P.SetMoment("combat")
			local label = page.crowd.NPCs.label
			local function Whole(words)
				r:Verdict(not label:IsTruncated(), ("%s: \"%s\" whole, letters x %.2f, %d of %d wide, %d high"):format(words,
					(label:GetText() or ""):gsub("\n", "/"), Steps.Num(label:GetTextScale()) or 0, Steps.Num(label:GetWrappedWidth()) or 0,
					Steps.Num(label:GetWidth()) or 0, Steps.Num(label:GetStringHeight()) or 0))
			end
			for _, side in ipairs({ true, false }) do
				horde = side
				for _, kind in ipairs({ "Repair", "Profession" }) do
					page.Stand("NPCs", "service:" .. kind)
					P.Paint()
					r:Sleep(1)
					Whole((side and "Horde " or "Alliance ") .. kind)
					r:Shot(("Nameplates, %s, %s"):format(side and "Horde" or "Alliance", kind), { behind = SettingsPanel })
					r:Sleep(1)
				end
			end
			-- (The other languages' longest, in the least room: beside a broad orc.)
			local room = 69.5
			for i, words in ipairs({ "Banquiers et commissaires-priseurs", "Estalajadeiros", "Bankiers und Auktionatoren", "Bankers and auctioneers" }) do
				ns.FitWords(label, words, room)
				r:Sleep(0.2)
				Whole("in " .. room)
				if i < 3 then
					r:Shot("long words: " .. words, { behind = SettingsPanel })
					r:Sleep(1)
				end
			end
			ns.HordeHere = real
			ns.TestKit.CloseSettings()
		end },
		{ key = "wheel", title = "Unit Frames: the wheel while a limit's arrow is up", handsOff = true, seconds = 15, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			local function Secret(...)
				for i = 1, select("#", ...) do if issecretvalue and issecretvalue((select(i, ...))) then return true end end
				return false
			end
			-- (What the page's scroll and its bar say: a secret one can't be summed by the game's own handler, B243.)
			local function Read(label, scroll)
				local bar = scroll.ScrollBar
				local range, ends, at, value = Secret(scroll:GetVerticalScrollRange()), Secret(bar:GetMinMaxValues()), Secret(scroll:GetVerticalScroll()), Secret(bar:GetValue())
				r:Log(("%s: secret range %s, bar's ends %s, scroll %s, bar's value %s; range %s, at %s"):format(label, tostring(range), tostring(ends),
					tostring(at), tostring(value), Steps.Show(scroll:GetVerticalScrollRange()), Steps.Show(scroll:GetVerticalScroll())))
				return range, ends
			end
			r:Log(("your health: secret %s; the game can leave children out of a frame's bounds: %s"):format(tostring(Secret(UnitHealth("player"))),
				tostring(UIParent.SetIgnoringChildrenForBounds ~= nil)))
			OwnPowers(r)
			ns.OpenOptions("HUD:units")
			r:Sleep(0.8)
			local P = ns.showPages["HUD:units"]
			local scroll, health = P.canvas.scroll, nil
			for _, limit in ipairs(P.rowOf.player.limits) do if limit.kind == "health" then health = limit end end
			if not r:Verdict(health ~= nil, "the Player frame has a health limit") then return end
			local function Limit(share)
				S.SetLimit(health, "out", share)
				P.kit.Refresh()
				P.Layout()
				r:Sleep(0.5)
			end
			P.Open(P.lineOf.player, true)
			Read("the page as it opened", scroll)
			Limit(0.7)
			local function Notch(label, page, way)
				local from = Steps.Num(page:GetVerticalScroll())
				page:GetScript("OnMouseWheel")(page, way)
				r:Sleep(0.6)
				local to = Steps.Num(page:GetVerticalScroll())
				r:Verdict(from and to and (way < 0 and to > from or way > 0 and to < from),
					("%s: a notch %s moves the page (%s to %s)"):format(label, way < 0 and "down" or "up", Steps.Show(from), Steps.Show(to)))
			end
			local arrows = Arrows(P.lineOf.player.sub.host)
			r:Verdict(arrows.up >= 1, ("%d of %d arrows up"):format(arrows.up, arrows.all))
			local range, ends = Read("arrow up", scroll)
			local whole = Steps.Num(scroll:GetVerticalScrollRange()) or 0
			r:Verdict(not range and not ends, "arrow up: the page's range and its bar are plain")
			Notch("arrow up", scroll, -1)
			Notch("arrow up", scroll, 1)
			r:Shot("the arrows on the Player frame's limits", { behind = SettingsPanel })
			-- Every arrow counted in the page's size again, as before the fix: the range goes hidden, the bar must not.
			local bars = {}
			local function Find(frame)
				local now = rawget(frame, "now")
				if type(now) == "table" and now.arrow then bars[#bars + 1] = now end
				for _, child in ipairs({ frame:GetChildren() }) do Find(child) end
			end
			Find(P.lineOf.player.sub.host)
			local function Counted(on)
				for _, bar in ipairs(bars) do
					bar:SetIgnoringChildrenForBounds(not on)
					bar:Hide()
					bar:Show()
				end
				r:Sleep(0.5)
			end
			if #bars > 0 and bars[1].SetIgnoringChildrenForBounds then
				Counted(true)
				range, ends = Read("arrow counted again", scroll)
				r:Verdict(range, "arrow counted again: the range is hidden, so the bar's own guard is what's tried")
				r:Verdict(not ends, "arrow counted again: the bar stays plain")
				local own = ns.ScrollRange(scroll) -- (what /cine find, a reload's place and a card opened below the edge ask too)
				r:Verdict(own ~= nil and not Secret(own) and math.abs(own - whole) <= 20,
					("arrow counted again: ns.ScrollRange gives a plain range, %s, by the page's own %s"):format(Steps.Show(own), Steps.Show(whole)))
				Notch("arrow counted again", scroll, -1)
				Notch("arrow counted again", scroll, 1)
				Counted(false)
				Read("arrow left out again", scroll)
			end
			-- Personal Resources has the same arrows (one maker, ShowKit.lua's Mark), up only with a limit of yours on there: logged,
			-- not judged (run q35e9: none on).
			ns.OpenOptions("HUD:prd")
			r:Sleep(0.8)
			local own, up = ns.showPages["HUD:prd"], 0
			for id, line in pairs(own.lineOf) do
				own.Open(line, true)
				r:Sleep(0.3)
				up = Arrows(own.canvas).up
				if up > 0 then
					r:Log("Personal Resources: an arrow up on its line " .. tostring(id))
					break
				end
			end
			r:Log(("Personal Resources: %d arrows up"):format(up))
			range, ends = Read("Personal Resources", own.canvas.scroll)
			r:Verdict(not range and not ends, "Personal Resources: the page's range and its bar are plain")
			if not range and (Steps.Num(own.canvas.scroll:GetVerticalScrollRange()) or 0) >= 1 then
				Notch("Personal Resources", own.canvas.scroll, -1)
			else
				r:Log("Personal Resources: nothing to scroll to, no notch tried")
			end
			ns.TestKit.CloseSettings()
			-- The bar's guard on a scroll frame of its own, never one that held a hidden range before.
			local box = CreateFrame("ScrollFrame", nil, UIParent, "UIPanelScrollFrameTemplate")
			box:SetSize(200, 100)
			box:SetPoint("CENTER", 0, 100)
			ns.SkinScroll(box)
			local child = CreateFrame("Frame", nil, box)
			child:SetSize(200, 400)
			box:SetScrollChild(child)
			local fed = CreateFrame("StatusBar", nil, child)
			fed:SetSize(100, 10)
			fed:SetPoint("TOPLEFT", 20, -20)
			fed:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
			local arrow = fed:CreateTexture(nil, "OVERLAY")
			arrow:SetSize(9, 6)
			arrow:SetColorTexture(1, 0, 0, 1)
			arrow:SetPoint("BOTTOM", fed:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
			fed:SetMinMaxValues(0, UnitHealthMax("player"))
			fed:SetValue(UnitHealth("player"))
			r:Sleep(0.4)
			range, ends = Read("sample", box)
			r:Verdict(range and not ends, "sample: the range is hidden and the bar stays plain")
			if not ends then
				box:SetVerticalScroll(300) -- (the player's error came from here)
				r:Sleep(0.1)
				Read("sample, scrolled to its end", box)
			end
			box:Hide()
		end },
		{ key = "bodies", title = "Nameplates & Names: its list and three bodies", handsOff = true, seconds = 60, run = function(r)
			-- Nameplates & Names (2026-12-27; offline: platesclearer.lua): its list and its three bodies in the real art.
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handlePlates", "handleNames" }) do r:Set(key, true) end
			ns.OpenOptions("Nameplates")
			r:Sleep(1.2)
			local P = ns.showPages.Nameplates
			local page = P.page
			if not r:Verdict(ns.PageOnScreen("Nameplates") and P.pictureFrame:GetEffectiveAlpha() > 0.9, "the page is on screen, its picture bright") then return end
			local function Shot(words)
				P.kit.Refresh()
				r:Sleep(0.6)
				r:Shot("Nameplates, " .. words, { behind = SettingsPanel })
				r:Sleep(1)
			end
			local function Loaded(words)
				r:Sleep(0.5)
				for key, f in pairs(page.crowd) do
					for name, model in pairs(f.figures) do
						if model:IsShown() then
							local file = model:GetModelFileID()
							r:Verdict(file ~= nil and model:IsVisible(), ("%s: %s's body (%s) is model %s"):format(words, key, name, Steps.Show(file)))
						end
					end
				end
			end
			local function Fold()
				for _, card in ipairs(P.cards) do card.open = nil end
				P.moreOpen, P.gameOpen = false, nil
				P.Fold(page.groups[1], false)
				P.Layout()
			end
			Fold()
			P.SetMoment("combat")
			Loaded("in a fight")
			Shot("folded, a fight, the enemy targeted")
			page.crowd.Friendly:Click()
			r:Verdict(page.crowd.Friendly.ring:IsShown() and page.crowd.Friendly.ring:GetAlpha() > 0.9 and P.pic.now[2] == 2, "a click on the friend targets them")
			Shot("the friend clicked")
			page.crowd.NPCs:Click()
			r:Verdict(page.crowd.NPCs.ring:GetAlpha() > 0.9 and page.crowd.NPCs.ring:IsShown(), "a click on the NPC targets them")
			-- (Each kind's body, its words beside it; the list open.)
			local ids = { "pet", "self", "service" }
			if not r:Proven("near, critters, mouse, plateparts, render: open and drawn, showpages q37bf") then
				for _, id in ipairs({ "near", "critters", "mouse", "plateparts", "render" }) do ids[#ids + 1] = id end
			end
			for _, id in ipairs(ids) do
				Fold()
				P.SetMoment("combat")
				if P.lineOf[id] then
					P.OpenLine(id)
					r:Sleep(0.3)
					r:Verdict(P.lineOf[id]:IsVisible() and P.lineOf[id].list.open == P.lineOf[id], id .. ": its line open, in sight")
					for key, f in pairs(page.crowd) do
						if f.label:IsShown() then
							local cut = f.label:IsTruncated()
							-- (Each in its own scale: the picture's stage is drawn smaller. q37bf's one fail was that, not the page.)
							local right, edge = Steps.Num(f.label:GetRight()), Steps.Num(P.pictureFrame:GetRight())
							if right and edge then right, edge = right * f.label:GetEffectiveScale(), edge * P.pictureFrame:GetEffectiveScale() end
							r:Verdict(not cut and right and edge and right <= edge, ("%s: \"%s\" beside %s fits (%s of %s)"):format(id, f.label:GetText(), key, Steps.Show(right), Steps.Show(edge)))
						end
					end
					if id == "critters" or id == "self" then Loaded(id) end
					Shot(id .. " open")
				end
			end
			Fold()
			if r:Proven("the cost (0.58 ms a click; about 1 ms a frame, in the noise) and who could stand there, showpages q37bf") then return end
			-- What it costs: a click's paint; frames a second with the bodies and without.
			local start = debugprofilestop()
			for _ = 1, 100 do P.Paint() end
			local paint = (debugprofilestop() - start) / 100
			r:Verdict(paint < 4, ("the page paints in %.2f ms, on a click"):format(paint))
			local function Rate(shown)
				local models = {}
				for _, f in pairs(page.crowd) do for _, model in pairs(f.figures) do if model:IsShown() then models[#models + 1] = model end end end
				if not shown then for _, model in ipairs(models) do model:Hide() end end
				r:Sleep(0.5)
				local from, count = GetTime(), 0
				while GetTime() - from < 3 do count = count + 1 r:Sleep(0) end
				local ms = (GetTime() - from) / count * 1000
				if not shown then for _, model in ipairs(models) do model:Show() end end
				return ms
			end
			local with, without, again = Rate(true), Rate(false), Rate(true)
			r:Log(("a frame takes %.2f ms with the bodies, %.2f ms without, %.2f ms with again (capped by your own FPS limit)"):format(with, without, again))
			-- Who could stand there: each asked for as the page would.
			local strip = CreateFrame("Frame", nil, UIParent)
			strip:SetFrameStrata("FULLSCREEN_DIALOG")
			strip:SetPoint("CENTER", 0, 60)
			local list = { 376, 928, 5497, 5515, 5479, 4138, 6368, 721, 1412, 620, 69 }
			strip:SetSize(#list * 120, 170)
			for i, npc in ipairs(list) do
				local model = CreateFrame("PlayerModel", nil, strip)
				local friend = i <= 6
				model:SetSize(118, friend and 100 or 60)
				model:SetPoint("BOTTOMLEFT", (i - 1) * 120, 30)
				model:SetCreature(npc)
				model:SetFacing(friend and 0 or 0.6)
				strip[i] = model
				local words = strip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				words:SetPoint("BOTTOM", strip, "BOTTOMLEFT", (i - 0.5) * 120, 8)
				words:SetText(npc)
			end
			ns.TestKit.CloseSettings()
			r:Sleep(1.5)
			for i, npc in ipairs(list) do r:Log(("NPC %d: model %s"):format(npc, Steps.Show(strip[i]:GetModelFileID()))) end
			r:Shot("who could stand there: friends 376 to 4138, then animals", { behind = strip })
			strip:Hide()
		end },
		{ key = "tipparts", title = "Tooltips: its Parts, each asked once", handsOff = true, seconds = 25, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handleTooltips", "mouseover" }) do r:Set(key, true) end
			r:Set("tooltipFullAfter", 2)
			r:Set("tooltipNoWaitQuest", false)
			for _, part in ipairs(ns.TOOLTIP_PARTS) do
				for _, when in ipairs({ "First", "Later" }) do
					local key = "tooltipShow" .. part .. when
					r:Set(key, ns.DEFAULTS[key])
				end
			end
			ns.OpenOptions("Tooltips")
			r:Sleep(1)
			local P = ns.showPages.Tooltips
			local page = P.page
			if not r:Verdict(ns.PageOnScreen("Tooltips") and P.On(), "the page is on screen, on") then return end
			local before = Settings()
			local start = debugprofilestop()
			P.OpenLine("parts")
			local first = debugprofilestop() - start
			page.Go(nil)
			start = debugprofilestop()
			P.OpenLine("parts")
			r:Verdict(first < 100, ("made and opened in %.1f ms, opened again in %.1f ms"):format(first, debugprofilestop() - start))
			r:Sleep(0.6)
			r:Shot("Parts, as it opens", { behind = SettingsPanel })
			r:Sleep(1)
			local function Lines(f)
				local n = 0
				for _, spot in ipairs(f.spots) do if spot:IsShown() then n = n + 1 end end
				return n
			end
			local function Look(view)
				local bad, last = {}, nil
				for _, bar in ipairs(page.bars) do
					local row = bar:GetParent()
					if row:IsVisible() then
						if row.text:GetRight() > bar:GetLeft() - 4 then bad[#bad + 1] = tostring(row.text:GetText()) .. " runs into its picks" end
						for _, button in ipairs(bar.buttons) do
							if button.words:GetStringWidth() > button:GetWidth() - 4 then bad[#bad + 1] = tostring(button.words:GetText()) .. " wider than its pick" end
						end
						last = row
					end
				end
				r:Verdict(last ~= nil and #bad == 0, view .. ": every row holds its words" .. (#bad > 0 and ": " .. table.concat(bad, " / ") or ""))
				return last
			end
			Look("Parts")
			local range = ns.ScrollRange(P.canvas.scroll) or 0
			r:Verdict(range < 1, ("all ten rows with no scrolling: %.1f to scroll"):format(range))
			local head = page.head
			local over = r:Overlaps(head, P.content)
			r:Verdict(#over == 0 and head.wait:GetLeft() > head.power:GetRight() and head.secs.title:GetRight() <= head:GetRight() + 1,
				"the title: name, switch, wait in one line, over: " .. (#over == 0 and "nothing" or table.concat(over, "; ")))
			r:Verdict(not P.pic.bar:IsShown(), "no buttons under the picture")
			-- The picture plays the wait.
			local gnoll = P.pic.stage.frames[3]
			-- (Your mouse at rest on a row has the picture try that row: left first, run qfa61.)
			for _, bar in ipairs(page.bars) do bar:GetParent():GetScript("OnLeave")(bar:GetParent()) end
			local rest = Lines(gnoll)
			gnoll:GetScript("OnEnter")(gnoll)
			r:Sleep(1)
			r:Verdict(rest == 1 and Lines(gnoll) == 1, "pointed at for 1 sec: its name alone")
			r:Sleep(1.6)
			r:Verdict(Lines(gnoll) == 7, "after 2 sec: all of it, lines: " .. Lines(gnoll))
			r:Shot("The gnoll pointed at for 2 sec", { behind = SettingsPanel })
			r:Sleep(1)
			gnoll:GetScript("OnLeave")(gnoll)
			r:Verdict(Lines(gnoll) == 1, "left: its name alone")
			-- Pointing at a row: its lines marked, and what it costs.
			local level, health
			for _, bar in ipairs(page.bars) do
				if #bar.parts == 3 and bar.parts[1] == "LevelPlayer" then level = bar end
				if bar.parts[1] == "Health" then health = bar end
			end
			local row = level:GetParent()
			local Enter, Gone = row:GetScript("OnEnter"), row:GetScript("OnLeave")
			local kb = collectgarbage("count")
			start = debugprofilestop()
			for _ = 1, 50 do Enter(row) Gone(row) end
			local ms = (debugprofilestop() - start) / 100
			r:Verdict(ms < 2, ("pointing at a row: %.2f ms, %.1f KB"):format(ms, (collectgarbage("count") - kb) / 100))
			Enter(row)
			r:Sleep(0.3)
			r:Shot("Level pointed at: its lines marked", { behind = SettingsPanel })
			r:Sleep(1)
			Gone(row)
			local moved = Diff(before, Settings(), "", {})
			r:Verdict(#moved == 0, "looking wrote: " .. (#moved == 0 and "nothing" or table.concat(moved, ", ")))
			-- Picks.
			health.buttons[1]:Click()
			r:Verdict(ns.db.tooltipShowHealthFirst == true and ns.db.tooltipShowHealthLater == true and health.picked == "now" and Lines(gnoll) == 2,
				"Health bar, Right away: saved, lit, in the picture")
			row:Click()
			r:Sleep(0.3)
			r:Verdict(page.view == "level", "Level's name leads to its three")
			Look("Level")
			for _, bar in ipairs(page.bars) do
				if #bar.parts == 1 and bar.parts[1] == "LevelEnemy" then bar.buttons[3]:Click() end
			end
			r:Verdict(not ns.db.tooltipShowLevelEnemyFirst and not ns.db.tooltipShowLevelEnemyLater and ns.db.tooltipShowLevelLater, "Enemies, Never: theirs alone")
			r:Shot("Level's own rows", { behind = SettingsPanel })
			r:Sleep(1)
			head.back:Click()
			-- (One a player had only at first: said, not lost.)
			ns.db.tooltipShowHealthLater = false
			P.kit.Refresh()
			r:Verdict(level.word:IsVisible() and health.word:IsVisible() and health.picked == nil, "Level says Mixed, Health bar says Only at first")
			page.Go("quests")
			r:Verdict(not head.secs:IsVisible() and not head.secs.title:IsVisible(), "Quests: no wait in its title")
			Look("Quests")
			r:Shot("Quests' own rows", { behind = SettingsPanel })
			r:Sleep(1)
			page.Go("parts")
			head.power:Click()
			r:Verdict(ns.db.tooltipFullAfter == 0 and Lines(gnoll) == 7 and not head.secs:IsVisible(), "switched off: every part, no wait")
			r:Verdict(not health.buttons[1]:IsEnabled() and health:GetAlpha() < 0.6, "switched off: the picks dimmed, no click taken")
			r:Sleep(0.3)
			r:Shot("Parts off", { behind = SettingsPanel })
			r:Sleep(1)
			head.power:Click()
			r:Sleep(0.3)
			r:Shot("On again: Mixed and Only at first", { behind = SettingsPanel })
			r:Sleep(1)
			head.back:Click()
			r:Verdict(page.view == nil and P.lineOf.parts:IsVisible() and P.pic.bar:IsShown(), "back: the page, its buttons there")
			ns.TestKit.CloseSettings()
		end },
		{ key = "nearline", title = "Nameplates & Names: enemies within a distance", handsOff = true, seconds = 20,
			proven = "showpages run 21 (qd966, Forever): no line at Any, there at 20 yd, back again; a click picks no target", run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handlePlates", "handleNames" }) do r:Set(key, true) end
			r:Set("plateNearYards", 0)
			NoEnemyRules(r)
			EnemyPlatesOn(r, { Enemies = true, EnemyNPCs = true, YourTarget = true }, true)
			ns.OpenOptions("Nameplates")
			r:Sleep(1.2)
			local P = ns.showPages.Nameplates
			if not r:Verdict(ns.PageOnScreen("Nameplates") and P.pictureFrame:GetEffectiveAlpha() > 0.9, "the page is on screen, its picture bright") then return end
			local near = P.lineOf.near
			P.Fold(near.group, true)
			P.Layout()
			P.kit.Refresh()
			r:Sleep(0.5)
			r:Verdict(P.lineOf.hostile:IsVisible() and not near:IsShown(), "at Any: Hostile NPCs' line there, no nearby line")
			r:Shot("Enemy open, at Any", { behind = SettingsPanel })
			local function Pick(words)
				P.OpenLine("render")
				local clicked = false
				for _, chip in ipairs(P.controls.plateNearYards.chips) do
					if chip.words:GetText() == words then chip:Click() clicked = true end
				end
				P.Open(P.lineOf.render, false)
				P.Fold(near.group, true)
				P.Layout()
				P.kit.Refresh()
				r:Sleep(0.5)
				return clicked
			end
			local yards = ns.L["%d yd"]:format(20)
			r:Verdict(Pick(yards) and ns.db.plateNearYards == 20, "20 yd clicked")
			local hits = near:IsVisible() and r:Overlaps(near, P.content) or { "not shown" }
			r:Verdict(near:IsVisible() and near.text:GetText() == ns.L["Enemies within %d yd"]:format(20), "20 yd: the line says " .. Steps.Show(near.text:GetText()))
			r:Verdict(#hits == 0, "20 yd: nothing over the line " .. table.concat(hits, "; "))
			r:Verdict(ns.db.plateAlwaysNearbyEnemies and not ns.db.plateAlwaysEnemies and not ns.db.plateAlwaysEnemyNPCs, "20 yd: the line has the Always, not the two kinds")
			r:Shot("Enemy open, at 20 yd", { behind = SettingsPanel })
			r:Verdict(Pick(ns.L["Any"]) and not near:IsShown() and not ns.db.plateAlwaysNearbyEnemies and ns.db.plateAlwaysEnemies
				and ns.db.plateAlwaysEnemyNPCs and true or false, "Any again: no line, the two kinds have it back")
			-- A When choice: its own button, no target picked.
			P.OpenSide(P.lineOf.hostile, "plates", true)
			S.SetWhen(P.lineOf.hostile.rows.plates)
			P.asked[P.lineOf.hostile.rows.plates.key] = true
			P.MakeAll()
			P.Layout()
			P.kit.Refresh()
			r:Sleep(0.5)
			local fight
			local function Find(frame)
				for _, child in ipairs({ frame:GetChildren() }) do
					if child.how and child.words and child.words:GetText() == S.WORD_NAMES.combat then fight = fight or child end
					Find(child)
				end
			end
			Find(P.lineOf.hostile.sub.host)
			if r:Verdict(fight ~= nil and fight:IsVisible(), "Hostile NPCs' In combat choice is there") then
				local now3 = P.pic.now
				now3[1], now3[2], now3[3] = 2, 3, 1
				P.SetMoment("mix")
				fight:Click()
				r:Verdict(now3[1] == 1 and now3[2] == 3 and now3[3] == 1, ("In combat clicked: a fight, still nobody targeted, still the open world (%d %d %d)"):format(now3[1], now3[2], now3[3]))
				r:Sleep(0.5)
				r:Shot("In combat clicked: nobody targeted", { behind = SettingsPanel })
			end
			ns.TestKit.CloseSettings()
		end },
		{ key = "nearplate", title = "Nameplates & Names: the picture and a real nameplate", seconds = 40,
			proven = "showpages run 21 (qd966, Forever): a yeti's nameplate 1, 0, 1 and the picture the same", run = function(r)
			if ns.Flag(IsInInstance()) then return r:Skip("in an instance: the open world's the question") end
			for _, key in ipairs({ "handlePlates", "handleNames" }) do r:Set(key, true) end
			for _, key in ipairs({ "followEnemyPlates", "followEnemyNames" }) do r:Set(key, false) end
			r:Set("plateNearYards", 0)
			NoEnemyRules(r)
			EnemyPlatesOn(r, { NearbyEnemies = true })
			ns.OpenOptions("Nameplates")
			r:Sleep(1)
			local P = ns.showPages.Nameplates
			ns.TestKit.CloseSettings()
			if not Steps.Need(r, "redTarget") then return r:Skip("no red mob") end
			if not Steps.Cine(r, true) then return end
			local guid = UnitGUID("target")
			local function Stage(label, on, want)
				EnemyPlatesOn(r, on)
				local till, body = GetTime() + 8
				repeat
					r:Sleep(0.25)
					local plate = C_NamePlate.GetNamePlateForUnit("target")
					body = plate and Steps.Num(ns.PlateBodyLevel(Steps.UnitOf(plate), plate))
				until body and (want and body >= 0.95 or not want and body <= 0.05) or GetTime() > till
				P.pic.now[1], P.pic.now[2], P.pic.now[3] = 2, 1, 1
				P.SetMoment("mix")
				P.page.Stand("Enemy", "hostile")
				local picture = P.page.Over("Enemy")
				if InCombatLockdown() or UnitGUID("target") ~= guid then
					r:Skip(label .. ": a fight started or your target changed")
					return false
				end
				r:Verdict(body ~= nil and (body >= 0.95) == want and (body <= 0.05) ~= want, ("%s: your target's nameplate at %s"):format(label, Steps.Show(body)))
				r:Verdict((picture == "plates") == want, ("%s: the picture has %s over it"):format(label, Steps.Show(picture)))
				r:Shot(label)
				return true
			end
			r:Prompt("Hands off for about 15 seconds", "Keep your target", nil, nil, true)
			if not Stage("1 the nearby line alone, Target on Never", { NearbyEnemies = true }, true) then return end
			if not Stage("2 no line on", {}, false) then return end
			Stage("3 moved: its kinds and Target", { Enemies = true, EnemyNPCs = true, YourTarget = true }, true)
		end },
	},
})

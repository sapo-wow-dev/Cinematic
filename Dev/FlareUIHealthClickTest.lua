-- /cine debug flareclick: FlareUI's click button over the health bar under
-- your character (FlareUI_ResourceHealthClick, a secure button new in 7.3.14)
-- with our fades (Support/FlareUI.lua).
-- Steps:
--   1 setup   FlareUI's Resource Bars and health bar on (a Reload if they were
--             off: put back after, for the next reload)
--   2 faded   hands off: CineMode on, the bar faded out, the button hidden
--   3 fight   you hit a mob and right-click the bar: the button there all
--             fight and over the bar, the mouse on it counted as hovering,
--             a shot after the click; every press and what was under it logged
--   4 after   hands off: the fight over, the bar faded, the button gone again
-- And its data bar (7.4.8, on its own row since B308), its steps run by name:
--   barsetup  its Data Bar on (a Reload if it was off: put back after)
--   barrow    hands off: CineMode hides it and it stays hidden, its click areas
--             gone; its row's key brings it back to full, the click areas too
--   barhover  you put the mouse on the hidden bar: counted as hovering it
--   barfight  you hit a mob: the bar hidden all fight, FlareUI's click areas up
--             there but taking no clicks; after it their clicks are back
-- Into CinematicDB.flareClickTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local CLICK = "FlareUI_ResourceHealthClick"
local function Bar() return _G.FlareUI_Resource_health end
local function Button() return _G[CLICK] end

local function Resource()
	local flare = _G.FlareUI
	local profile = type(flare) == "table" and type(flare.db) == "table" and flare.db.profile
	local uf = type(profile) == "table" and profile.unitframes
	return type(uf) == "table" and type(uf.resource) == "table" and uf or nil
end

local function Alpha(frame)
	local alpha = frame:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return alpha
end

local function Fields(r, label)
	r:Fields(label, {
		barShown = function() return Bar():IsVisible() end,
		barAlpha = function() return Bar():GetEffectiveAlpha() end,
		barFaded = function() return ns.IsFaded(Bar()) end,
		barRect = function() return table.concat({ Bar():GetRect() }, ", ") end,
		buttonShown = function() return Button():IsShown() end,
		buttonRect = function() return table.concat({ Button():GetRect() }, ", ") end,
		show = function() return _G.FlareUI.Visibility:GetShow("rb_health") end,
		standIn = function() return ns.hoverStandIn[Button()] == Bar() end,
		lockdown = function() return InCombatLockdown() end,
	})
end

-- The button over the bar: both rects in screen pixels, within 2.
local function Covers()
	local bar, button = Bar(), Button()
	local l, b, w, h = bar:GetRect()
	local bl, bb, bw, bh = button:GetRect()
	if not (l and bl) then return false end
	local s, t = bar:GetEffectiveScale(), button:GetEffectiveScale()
	return math.abs(l * s - bl * t) < 2 and math.abs(b * s - bb * t) < 2
		and math.abs(w * s - bw * t) < 2 and math.abs(h * s - bh * t) < 2
end

-- What's under the mouse, by name (the button, the bar, or whatever else).
local function Focus()
	local focus = ns.MouseFocus and ns.MouseFocus()
	if not focus then return "nothing" end
	if focus.IsForbidden and focus:IsForbidden() then return "a forbidden frame" end
	return focus.GetDebugName and focus:GetDebugName() or "unnamed"
end

local function Hovered()
	for _, entry in ipairs(ns.managed) do
		if entry.frame == Bar() then return ns.IsEntryHovered(entry) and true or false end
	end
end

-- The fight step's watch: everything it sees goes in the log as it happens,
-- so a click that does nothing still says why (run qabf8: stuck, no word).
local function Watch(r, seen)
	local events = CreateFrame("Frame")
	local function Note(label)
		r:Log(("%s: button shown %s, bar alpha %s, mouse on %s, over the bar %s, lockdown %s"):format(label,
			tostring(Button():IsShown()), tostring(Alpha(Bar()) or "secret"), Focus(),
			tostring(ns.Flag(Bar():IsMouseOver())), tostring(InCombatLockdown())))
	end
	events:SetScript("OnEvent", function(_, event, mouseButton)
		if event == "PLAYER_REGEN_DISABLED" then
			-- (After Support/FlareUI.lua's own handler: it registered first.)
			seen.fights = seen.fights + 1
			r:Log(("fight starts: combat row %s, stays in combat %s, CineMode %s, row forced %s"):format(
				tostring(ns.IsCombatShowOn("prd")), tostring(ns.StaysInCombat()), tostring(ns.IsCineModeOn()),
				tostring(ns.db.frameForce.prd)))
			Note("at the fight's start")
		elseif event == "PLAYER_REGEN_ENABLED" then
			-- (No right-click yet: the step waits on for the next fight.)
			Note("the fight ends")
		elseif InCombatLockdown() then
			Note("you pressed " .. tostring(mouseButton))
			-- (A right-click elsewhere is logged, and the step goes on waiting.)
			if mouseButton == "RightButton" and ns.Flag(Bar():IsMouseOver()) then
				seen.rightAt = seen.rightAt or GetTime()
				seen.hovered = seen.hovered or Hovered()
			end
		end
	end)
	for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GLOBAL_MOUSE_DOWN" }) do
		if not pcall(events.RegisterEvent, events, event) then r:Log("no event " .. event) end
	end
	local samples = 0
	local ticker = C_Timer.NewTicker(0.25, function()
		if not InCombatLockdown() then return end
		samples = samples + 1
		if (Alpha(Bar()) or 1) > 0 then seen.barUp = true end
		if Button():IsShown() then seen.shown = true seen.covers = seen.covers or Covers() else seen.hidden = true end
		if samples == 4 then
			Note("a second into the fight")
			Fields(r, "in the fight")
		end
		if Focus() == CLICK then
			local hovered = Hovered()
			if seen.hovered == nil then
				Note("mouse on the button, counted as hovering " .. tostring(hovered))
			end
			seen.hovered = seen.hovered or hovered
		end
	end)
	return function()
		ticker:Cancel()
		events:UnregisterAllEvents()
	end
end

-- The data bar: its row, its saved switch, its click areas.
local BAR_ROW = "addon:flareDataBar"
local function DataBar() return _G.FlareUI_DataBar end
local function DataBarDB()
	local flare = _G.FlareUI
	local profile = type(flare) == "table" and type(flare.db) == "table" and flare.db.profile
	return type(profile) == "table" and type(profile.databar) == "table" and profile.databar or nil
end
local function DataBarEntry()
	for _, entry in ipairs(ns.managed) do
		if entry.frame == DataBar() then return entry end
	end
end
-- How many there are, how many take clicks, and whether their holder is up.
local function Areas()
	local count, clicks = 0, 0
	while _G["FlareUIDataBarClick" .. (count + 1)] do
		count = count + 1
		if ns.Flag(_G["FlareUIDataBarClick" .. count]:IsMouseClickEnabled()) then clicks = clicks + 1 end
	end
	local holder = _G.FlareUIDataBarClicks
	return count, clicks, holder and ns.Flag(holder:IsShown()) or false
end
local function BarLine()
	local count, clicks, up = Areas()
	local entry = DataBarEntry()
	return ("bar alpha %s (ours %s, its own %s), %d click areas, %d take clicks, their holder up %s"):format(
		tostring(Alpha(DataBar())), tostring(entry and entry.alpha), tostring(entry and entry.baseAlpha), count, clicks, tostring(up))
end
local function ForceBar(state)
	ns.db.frameForce[BAR_ROW] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[BAR_ROW] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end
local function Nil(value) if value == "<nil>" then return nil end return value end

ns.TestKit.Define({
	name = "flareclick",
	key = "flareClickTest",
	title = "FlareUI health bar clicks",
	about = "the click button over FlareUI's health bar: gone while the bar is faded, there in a fight",
	needs = "a mob you can fight for about 10 s",
	addons = { "FlareUI" },
	-- (A mouse click on a mouse-and-keyboard button: run qec89 began in the
	-- Gamepad UI and was cut off by switching out of it mid-fight.)
	gamepad = false,
	cineMode = true,
	files = { "Support/FlareUI.lua" },
	context = function()
		return ("FlareUI up: %s, health bar: %s, its button: %s"):format(tostring(ns.AddonUp("FlareUI")),
			tostring(Bar() ~= nil), tostring(Button() ~= nil))
	end,
	putBack = function(extra)
		local row = extra["flare:row"]
		if type(row) == "table" then
			local was = row.was
			if was == "<nil>" then was = nil end
			ns.db.combatShow[row.key] = was
			if ns.BumpSettings then ns.BumpSettings() end
		end
		local pull = extra["flare:pull"]
		if pull ~= nil then
			if pull == "<nil>" then pull = nil end
			ns.db.fightWaitPull = pull
		end
		local barRow = extra["flare:barRow"]
		if type(barRow) == "table" then
			ns.db.cineShow[BAR_ROW], ns.db.combatShow[BAR_ROW] = Nil(barRow.cine), Nil(barRow.combat)
			ns.db.enemyShow[BAR_ROW], ns.db.stayInCombat = Nil(barRow.enemy), Nil(barRow.stays)
			ForceBar(Nil(barRow.force))
			if ns.BumpSettings then ns.BumpSettings() end
		end
		local barDB = DataBarDB()
		if barDB and extra["flare:databar"] ~= nil then barDB.enabled = Nil(extra["flare:databar"]) end
		local uf = Resource()
		local was = extra["flare:resource"]
		if uf and type(was) == "table" then
			uf.enabled, uf.resource.enabled = was.frames, was.module
			uf.resource.bars = uf.resource.bars or {}
			uf.resource.bars.health = uf.resource.bars.health or {}
			uf.resource.bars.health.enabled = was.health
		end
		if extra.cineWas ~= nil and ns.IsCineModeOn and Cinematic_ToggleCineMode
			and (ns.IsCineModeOn() and true or false) ~= extra.cineWas then
			Cinematic_ToggleCineMode()
		end
		if type(was) == "table" then return "FlareUI's bar switches as they were (from the next reload)" end
	end,
	steps = {
		{ key = "setup", title = "FlareUI's health bar on", run = function(r)
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			-- (The fight step is about a bar that shows in fights: run qa8fc's
			-- player had that row unticked, and there was nothing to click.)
			local key = ns.FollowKey("prd")
			local was = ns.db.combatShow[key]
			r:Keep("flare:row", { key = key, was = was == nil and "<nil>" or was })
			ns.db.combatShow[key] = true
			if ns.BumpSettings then ns.BumpSettings() end
			r:Log(("health bar row in fights: was %s (%s), on for this test: %s"):format(tostring(was), key,
				tostring(ns.IsCombatShowOn("prd"))))
			-- (And Wait at pull, on by default, holds the bar till your health
			-- changes: run q0fb3's bar was still away a second into the fight.)
			local pull = ns.db.fightWaitPull
			r:Keep("flare:pull", pull == nil and "<nil>" or pull)
			ns.db.fightWaitPull = false
			if ns.BumpSettings then ns.BumpSettings() end
			local uf = Resource()
			if not uf then r:Fail("FlareUI's settings didn't load") return end
			if Bar() and Button() then r:Log("its health bar and button are already made") return end
			local bars = uf.resource.bars
			r:Keep("flare:resource", { frames = uf.enabled, module = uf.resource.enabled,
				health = bars and bars.health and bars.health.enabled })
			uf.enabled, uf.resource.enabled = true, true
			uf.resource.bars = bars or {}
			uf.resource.bars.health = uf.resource.bars.health or {}
			uf.resource.bars.health.enabled = true
			r:WaitFor("Reload, to make FlareUI's health bar",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "faded", title = "bar faded, button hidden", run = function(r)
			if not (Bar() and Button()) then r:Fail("no health bar or button (FlareUI's Resource Bars)") return end
			if not Steps.Need(r, "outOfFight") then r:Skip("still in a fight") return end
			if not Steps.Cine(r, true) then return end
			local faded = r:WaitStable(function() return Alpha(Bar()) == 0 and not Button():IsShown() end, 1, 30)
			Fields(r, "faded")
			r:Verdict(faded, "out of a fight the bar is faded out and its button hidden")
			r:Shot("CineMode, no health bar under your character")
		end },
		{ key = "fight", title = "button there in a fight", run = function(r)
			if not (Bar() and Button()) then r:Fail("no health bar or button") return end
			local seen = { fights = 0 }
			local stop = Watch(r, seen)
			local _, answer = r:WaitFor("Hit a mob. While you fight, right-click your health bar under your "
				.. "character. If the fight ends first, hit another.", {
				check = function() return seen.rightAt and GetTime() - seen.rightAt > 1.5 end,
				buttons = { "Can't do it" },
			})
			if seen.rightAt then r:Shot("after your right-click: your menu, or not") end
			stop()
			if answer == "Can't do it" and seen.fights == 0 then r:Skip("no fight") return end
			r:Verdict(seen.barUp == true, "the health bar itself came up in the fight")
			r:Verdict(seen.shown == true and not seen.hidden, ("the button is there all fight (shown %s, hidden %s)")
				:format(tostring(seen.shown == true), tostring(seen.hidden == true)))
			r:Verdict(seen.covers == true, "the button sits over the bar")
			if not seen.rightAt then r:Skip("no right-click on the bar") return end
			r:Verdict(seen.hovered == true,
				("you right-clicked the bar, and the mouse on the button counted as hovering it (%s)")
					:format(tostring(seen.hovered)))
		end },
		{ key = "after", title = "fight over, button gone", run = function(r)
			if not (Bar() and Button()) then r:Fail("no health bar or button") return end
			if not Steps.Need(r, "outOfFight", { ask = "Finish the fight and move the mouse off your health bar" }) then
				r:Skip("still in a fight")
				return
			end
			local gone = r:WaitStable(function() return Alpha(Bar()) == 0 and not Button():IsShown() end, 1, 90)
			Fields(r, "after the fight")
			if gone then
				r:Pass("faded again after the fight, the button hidden")
			elseif Alpha(Bar()) == nil then
				r:Log("the game still draws the bar from your health (secret): not judged")
			else
				r:Fail("the bar or its button still up 90 s after the fight")
			end
		end },
		{ key = "barsetup", title = "FlareUI's data bar on", gameOnly = "FlareUI's own bar and a Reload", run = function(r)
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			local db = DataBarDB()
			if not db then r:Fail("FlareUI's settings didn't load") return end
			-- (Its row hidden in fights, CineMode staying on in them: the case that took clicks.)
			local function Was(value) if value == nil then return "<nil>" end return value end
			r:Keep("flare:barRow", { cine = Was(ns.db.cineShow[BAR_ROW]), combat = Was(ns.db.combatShow[BAR_ROW]),
				enemy = Was(ns.db.enemyShow[BAR_ROW]), stays = Was(ns.db.stayInCombat), force = Was(ns.db.frameForce[BAR_ROW]) })
			ns.db.cineShow[BAR_ROW], ns.db.combatShow[BAR_ROW], ns.db.stayInCombat = false, false, true
			-- (Target enemy too, ticked by default: runs qcd07 and q24f8, the mob you target before you hit it
			-- brought the bar up, and it was fading out as the fight began.)
			ns.db.enemyShow[BAR_ROW] = false
			ForceBar(nil)
			if ns.BumpSettings then ns.BumpSettings() end
			if DataBar() then r:Log("its data bar is already made: " .. BarLine()) return end
			r:Keep("flare:databar", Was(db.enabled))
			db.enabled = true
			r:WaitFor("Reload, to make FlareUI's data bar",
				{ check = function() return DataBar() ~= nil end, buttons = { { kind = "reload" } } })
		end },
		{ key = "barrow", title = "data bar hidden, shown (hands off)", handsOff = true, gameOnly = "FlareUI's own bar",
			run = function(r)
			if not DataBar() then r:Fail("no data bar") return end
			if not Steps.Need(r, "outOfFight") then r:Skip("still in a fight") return end
			r:Log("FlareUI's own Show for it: " .. tostring(_G.FlareUI.Visibility:GetShow("databar")))
			if not Steps.Cine(r, true) then return end
			local entry = DataBarEntry()
			r:Verdict(entry ~= nil and entry.group == BAR_ROW, "the data bar is ours, on its own row")
			local count = Areas()
			local hidden = r:WaitStable(function()
				local _, _, up = Areas()
				return Alpha(DataBar()) == 0 and not up
			end, 3, 20)
			r:Log(BarLine())
			r:Verdict(hidden and count > 0, "CineMode: the bar hidden for 3 s, its click areas gone")
			r:Shot("CineMode, no bar along the bottom of the screen")
			ForceBar("show")
			local shown = r:WaitStable(function()
				local _, clicks, up = Areas()
				return (Alpha(DataBar()) or 0) > 0.95 and up and clicks > 0
			end, 1.5, 15)
			r:Log(BarLine())
			r:Verdict(shown, "shown by its key: at full, its click areas back")
			r:Shot("the data bar along the bottom of the screen")
			ForceBar(nil)
			r:Verdict(r:WaitStable(function() return Alpha(DataBar()) == 0 end, 1, 15), "key let go: hidden again")
		end },
		{ key = "barhover", title = "the mouse on the hidden data bar", gameOnly = "your mouse on FlareUI's own bar",
			run = function(r)
			if not DataBar() then r:Fail("no data bar") return end
			if not Steps.Cine(r, true) then return end
			local entry = DataBarEntry()
			if not entry then r:Fail("the data bar isn't ours to fade") return end
			local over, counted, best = 0, 0, 0
			r:WaitFor("Put the mouse at the very bottom edge of the screen, in the middle, and keep it there.", {
				check = function()
					if ns.Flag(DataBar():IsMouseOver()) then
						over = over + 1
						if ns.FrameEntryHovered(entry, ns.MouseFocus and ns.MouseFocus()) then counted = counted + 1 end
						best = math.max(best, entry.alpha or 0)
					end
					return over >= 20
				end,
				buttons = { "Can't do it" },
			})
			if over < 20 then r:Skip("the mouse wasn't on the bar") return end
			entry.row = entry.row or ns.HoverRowFor(entry)
			r:Log(("row %s up by the mouse %s, best alpha %.2f; %s"):format(tostring(entry.row),
				tostring((ns.HoverRowsNow())[entry.row] ~= nil), best, BarLine()))
			r:Verdict(counted >= over * 0.9, ("the mouse on the hidden bar counts as hovering it (%d of %d looks)"):format(counted, over))
		end },
		{ key = "barfight", title = "no clicks on the hidden data bar in a fight", gameOnly = "a fight and FlareUI's secure buttons",
			run = function(r)
			if not DataBar() then r:Fail("no data bar") return end
			if not Steps.Need(r, "outOfFight", { ask = "Finish the fight and move the mouse off the bottom edge" }) then
				r:Skip("still in a fight")
				return
			end
			if not Steps.Cine(r, true) then return end
			-- (Hidden first, the mouse off it: its Mouseover hold and fade would read as up in the fight.)
			local _, gaveUp = r:WaitFor("Move the mouse to the middle of the screen, till the bar along the bottom is gone.", {
				check = function() return Alpha(DataBar()) == 0 and not ns.Flag(DataBar():IsMouseOver()) end,
				buttons = { "Can't do it" },
			})
			if gaveUp == "Can't do it" then r:Fail("the bar didn't hide out of the fight: " .. BarLine()) return end
			local errors = 0
			local looks, seenUp, holderUp, took, count = 0, 0, 0, 0, 0
			local overAt, line = nil, {}
			local ticker = C_Timer.NewTicker(0.25, function()
				if ns.Flag(DataBar():IsMouseOver()) then overAt = GetTime() end
				if not InCombatLockdown() then return end
				-- (The mouse on it, or within its hold and fade: its own business, not counted.)
				if overAt and GetTime() - overAt < 6 then
					if #line < 30 then line[#line + 1] = ("mouse %.1f s ago: %.2f"):format(GetTime() - overAt, Alpha(DataBar()) or -1) end
					return
				end
				looks = looks + 1
				if #line < 30 then line[#line + 1] = ("%.2f"):format(Alpha(DataBar()) or -1) end
				local clicks, up
				count, clicks, up = Areas()
				if (Alpha(DataBar()) or 1) > 0.05 then seenUp = seenUp + 1 end
				if up then holderUp = holderUp + 1 end
				if clicks > 0 then took = took + 1 end
				if looks == 4 then r:Log("a second into the fight: " .. BarLine()) end
			end)
			local blocked = CreateFrame("Frame")
			blocked:RegisterEvent("ADDON_ACTION_BLOCKED")
			blocked:SetScript("OnEvent", function(_, _, addon, what)
				errors = errors + 1
				r:Log(("BLOCKED %s %s"):format(tostring(addon), tostring(what)))
			end)
			r:WaitFor("Hit a mob, mouse off the bottom edge of the screen.",
				{ check = function() return looks >= 12 end, buttons = { "Can't do it" } })
			if looks == 0 then
				ticker:Cancel() blocked:UnregisterAllEvents()
				r:Skip("no fight")
				return
			end
			r:Shot("in the fight: no bar along the bottom of the screen")
			r:Log("the bar's alpha, look by look: " .. table.concat(line, ", "))
			r:Verdict(seenUp == 0, ("the bar stays hidden in the fight (up in %d of %d looks)"):format(seenUp, looks))
			r:Log(("FlareUI has its click areas up there in %d of %d looks"):format(holderUp, looks))
			r:Verdict(count > 0 and took == 0, ("none of its %d click areas takes clicks (%d of %d looks did)"):format(count, took, looks))
			local over = Steps.Need(r, "outOfFight", { ask = "Finish the fight." })
			ticker:Cancel()
			r:Sleep(1)
			local clicks
			count, clicks = Areas()
			r:Log("after the fight: " .. BarLine())
			if over then r:Verdict(clicks == count, ("their clicks are back after it (%d of %d)"):format(clicks, count)) end
			blocked:UnregisterAllEvents()
			r:Verdict(errors == 0, "nothing blocked by the game")
		end },
	},
})

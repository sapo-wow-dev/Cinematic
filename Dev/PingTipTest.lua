-- /cine debug pingtip: can a minimap ping show a tooltip at the pinged spot
-- with what's there (the game's own minimap hover tooltip, GameTooltip
-- SetMinimapMouseover, Blizzard Minimap.lua Minimap_OnUpdate), shown there for
-- a few seconds after your mouse leaves? Mouse and keyboard (gamepad UI off).
--   1 ping   you ping a dot (quest area, node, party member) and move the
--            mouse off the minimap. Logged: Minimap:PingLocation's x, y
--            (hooked), MINIMAP_PING's arguments where an addon can have it
--            (not Forever 71139: unknown event, its callback way forbidden),
--            and our own tooltip filled by
--            SetMinimapMouseover in the click itself (mouse on the dot)
--            (PASS/FAIL), shot of it at the ping spot
--   2 point  hands off, mouse away: the pretend mouse at the ping spot
--            (Minimap:SetUsingSoftCursor + UpdateMouseoverAtPoint, rule
--            forever.minimap.soft-cursor-sweep says game 70862+ ignores the
--            point) then SetMinimapMouseover on our tooltip: lines or none
--            (PASS/FAIL), shot
-- Not covered: someone else's ping (needs a group). Into
-- CinematicDB.pingTipTestLog. Dev copy only.
local _, ns = ...

local tip
local function Tip()
	if not tip then tip = CreateFrame("GameTooltip", "CinematicPingTipProbe", UIParent, "GameTooltipTemplate") end
	return tip
end

local function Show(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	return tostring(value)
end

-- What the last ping gave: from the hook and the event.
local ping = {}
local hooked = false
-- (Run 1, 2026-11-30: RegisterEvent("MINIMAP_PING") errors "unknown event" on
-- Forever 71139, and RegisterEventCallback is forbidden to addons. Every
-- argument is logged where the event does come (retail).)
local events = CreateFrame("Frame")
local listening = false
local registered
local function OnCallback(...)
	if not listening then return end
	local args = {}
	for i = 1, select("#", ...) do args[i] = Show((select(i, ...))) end
	ping.event = { args = table.concat(args, ", "), count = select("#", ...), at = GetTime() }
end

-- Our tooltip at a spot on the minimap (minimap units from its middle).
local function TipAt(r, label, x, y)
	local t = Tip()
	t:SetOwner(Minimap, "ANCHOR_NONE")
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", Minimap, "CENTER", x + 8, y - 8)
	local ok, err = pcall(t.SetMinimapMouseover, t)
	local okLines, lines = pcall(t.NumLines, t)
	local shown = ok and okLines and type(lines) == "number" and lines > 0
	if shown then t:Show() else t:Hide() end
	local okText, first = pcall(function() return _G.CinematicPingTipProbeTextLeft1:GetText() end)
	r:Log(("%s: SetMinimapMouseover ok %s%s, lines %s, first line %s"):format(label, tostring(ok),
		ok and "" or (" (" .. tostring(err) .. ")"), okLines and tostring(lines) or "error",
		okText and Show(first) or "error"))
	return shown
end

ns.TestKit.Define({
	name = "pingtip",
	key = "pingTipTest",
	title = "Minimap ping tooltip",
	about = "can a minimap ping show what's at the pinged spot in a tooltip there",
	needs = "Outdoors, a dot on your minimap (quest area, node, party member)",
	gamepad = false,
	files = { "Dev/PingTipTest.lua" },
	context = function()
		return ("minimap shown %s, alpha %s, scale %s, soft cursor API %s"):format(
			tostring(Minimap:IsVisible()), tostring(Minimap:GetEffectiveAlpha()), tostring(Minimap:GetEffectiveScale()),
			tostring(Minimap.SetUsingSoftCursor ~= nil and Minimap.UpdateMouseoverAtPoint ~= nil))
	end,
	steps = {
		{ key = "ping", title = "your ping on a dot, our tooltip in the click", run = function(r)
			r:Require(not InCombatLockdown(), "out of a fight")
			ping = {}
			if not hooked then
				hooked = true
				-- (In the click: the mouse is on the dot, so the hover answer is that dot.)
				hooksecurefunc(Minimap, "PingLocation", function(_, x, y)
					ping.x, ping.y, ping.at = x, y, GetTime()
					local run = ns.TestKit.Running()
					if run and run.def.name == "pingtip" and run.step and run.step.key == "ping" then
						ping.inClick = TipAt(run, "in the click", x, y)
					end
				end)
			end
			-- (RegisterEventCallback for it is forbidden to addons: run 1's error.
			-- Not tried; only a plain RegisterEvent, which retail may take.)
			if registered == nil then
				registered = pcall(events.RegisterEvent, events, "MINIMAP_PING")
				if registered then events:SetScript("OnEvent", function(_, ...) OnCallback(...) end) end
				r:Log("RegisterEvent(MINIMAP_PING): " .. tostring(registered))
			end
			r:Log("Cinematic's own ping watcher (Frames.lua): " .. tostring(ns.pingWatchHow))
			listening = true
			r:WaitFor("Hover the minimap so it shows, PING a dot on it (left-click a quest area, node or party member). Then move the mouse OFF the minimap", {
				check = function() return ping.at ~= nil and not Minimap:IsMouseOver() end })
			r:Sleep(0.3)
			listening = false
			r:Log(("PingLocation hook: x %s, y %s (minimap units from its middle)"):format(Show(ping.x), Show(ping.y)))
			local e = ping.event
			r:Log(e and ("MINIMAP_PING callback for your own ping: %d args: %s; %.2f s after the click"):format(
				e.count, e.args, e.at - ping.at) or "MINIMAP_PING callback: none came for your own ping")
			r:Shot("our tooltip at the ping spot, filled in the click", { behind = { Tip() } })
			r:Verdict(ping.inClick == true, "our tooltip filled by SetMinimapMouseover in the click")
			Tip():Hide()
		end },
		{ key = "point", title = "mouse away: the pretend mouse at the ping spot", run = function(r)
			if not ping.x then r:Skip("no ping from step 1") return end
			r:Require(not InCombatLockdown(), "out of a fight")
			r:WaitFor("Hands off: keep the mouse off the minimap", { handsOff = true,
				check = function() return not Minimap:IsMouseOver() end })
			local scale = Minimap:GetEffectiveScale()
			local cx, cy = Minimap:GetCenter()
			local sx, sy = (cx + ping.x) * scale, (cy + ping.y) * scale
			r:Log(("ping spot on screen: %.1f, %.1f (scale %.3f)"):format(sx, sy, scale))
			local okSoft = pcall(Minimap.SetUsingSoftCursor, Minimap, true)
			local okAt, err = pcall(Minimap.UpdateMouseoverAtPoint, Minimap, sx, sy)
			r:Log(("soft cursor on %s; UpdateMouseoverAtPoint ok %s%s"):format(tostring(okSoft), tostring(okAt),
				okAt and "" or (" (" .. tostring(err) .. ")")))
			local okData, data = pcall(C_TooltipInfo.GetMinimapMouseover)
			local lines = okData and type(data) == "table" and not (issecretvalue and issecretvalue(data)) and data.lines
			r:Probe({ label = "GetMinimapMouseover lines at the ping spot", rule = "forever.minimap.soft-cursor-sweep" },
				function() return type(lines) == "table" and #lines or 0 end)
			local shown = TipAt(r, "pretend mouse at the ping spot", ping.x, ping.y)
			r:Shot("pretend mouse: our tooltip at the ping spot", { behind = { Tip() } })
			pcall(Minimap.SetUsingSoftCursor, Minimap, false)
			r:Verdict(shown, "our tooltip filled at the ping spot with the mouse away")
			r:Sleep(1)
			Tip():Hide()
		end },
	},
})

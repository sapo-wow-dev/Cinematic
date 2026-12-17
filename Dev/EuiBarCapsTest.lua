-- /cine debug euibarcaps: EllesmereUI's bag bar and micro menu end caps (the
-- gryphons) while CineMode fades those bars. A player's report (Discord,
-- 2026-12-17, Forever): "action bar end cap still showing up when attached to
-- bags in Ellesmere UI" (bug list B83). Lead from the code, NOT yet seen in
-- game: EllesmereUI draws those caps on a frame of its own (a child of its
-- EllesmereEAB_BagBar / EllesmereEAB_MicroBar follower) and copies alpha onto
-- it only when ITS fader writes the game's BagsBar / MicroMenuContainer
-- (EUI ns.AB_FadeTwin); our fade writes that alpha itself.
--   1 set    the End Caps checklist put on for both sides of the Bag Bar and
--            the Micro Menu (EllesmereUI's own saved settings, put back
--            after), then a Reload so EllesmereUI builds them
--   1b caps  the cap frames found and logged (PASS: one for each bar)
--   2 fade   the Bags and Micro menu rows off, CineMode on: once the game's
--            bars sit at 0, each cap frame's alpha and effective alpha, and a
--            shot (PASS: the caps are gone with their bar, under 0.05)
-- Into CinematicDB.euiBarCapsTestLog. Dev copy only.
local _, ns = ...

local SETTINGS = { "cineShow", "frameRules", "mouseover", "handleFrames", "handleAddonFrames" }
local BARS = {
	{ key = "BagBar", holder = "EllesmereEAB_BagBar", game = "BagsBar", row = "bags" },
	{ key = "MicroBar", holder = "EllesmereEAB_MicroBar", game = "MicroMenuContainer", row = "micro" },
}

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

local function Eab()
	local lite = _G.EllesmereUI and _G.EllesmereUI.Lite
	return lite and lite.GetAddon and lite.GetAddon("EllesmereUIActionBars", true)
end

local function BarSettings(key)
	local eab = Eab()
	local p = eab and eab.db and eab.db.profile
	return p and p.bars and p.bars[key], eab
end

-- The cap frame: a frame under the bar's follower (or under a frame of EUI's
-- on it) that holds two textures and nothing else.
local function FindCapHost(holder)
	if not holder then return nil end
	local function Look(parent)
		for _, kid in ipairs({ parent:GetChildren() }) do
			if kid:GetNumRegions() == 2 and kid:GetNumChildren() == 0 then return kid end
		end
	end
	local found = Look(holder)
	if found then return found end
	for _, kid in ipairs({ holder:GetChildren() }) do
		found = Look(kid)
		if found then return found end
	end
end

local function Read(frame)
	if not frame then return "missing" end
	return ("alpha %s, effective %s, shown %s, visible %s"):format(tostring(Plain(frame:GetAlpha())),
		tostring(Plain(frame:GetEffectiveAlpha())), tostring(Plain(frame:IsShown())), tostring(Plain(frame:IsVisible())))
end

local function Repaint()
	local _, eab = BarSettings("MainBar")
	if eab and eab.ApplyPaddingForBar then pcall(eab.ApplyPaddingForBar, eab, "MainBar") end
end

local caps = {}

ns.TestKit.Define({
	name = "euibarcaps",
	key = "euiBarCapsTest",
	title = "EllesmereUI bag bar and micro menu end caps fade with their bar",
	about = "End Caps on for the Bag Bar and Micro Menu, then CineMode fades them: the caps must go too",
	settings = SETTINGS,
	files = { "Frames.lua", "Support/EllesmereUI.lua" },
	cineMode = true,
	gamepad = false,
	addons = { "EllesmereUI", "EllesmereUIActionBars" },
	needs = "WoW Forever, EllesmereUI's action bars on, out of a fight, the bag bar and micro menu showing",
	putBack = function(extra)
		local said = {}
		for _, bar in ipairs(BARS) do
			local s = BarSettings(bar.key)
			for _, side in ipairs({ "endCapLeft", "endCapRight" }) do
				local kept = extra[bar.key .. side]
				if s and kept ~= nil then
					if kept == "nil" then s[side] = nil else s[side] = kept end
					said[#said + 1] = bar.key .. " " .. side
				end
			end
		end
		if #said > 0 and not InCombatLockdown() then Repaint() end
		if extra.cineTurnedOn == true and ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
		return "EllesmereUI end caps put back (" .. table.concat(said, ", ") .. "), CineMode as it was"
	end,
	steps = {
		{ key = "set", title = "end caps on for the bag bar and micro menu (saved), then a Reload builds them", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			-- (q236a, 2026-12-17: the layout pass run by hand built nothing, its stamp is
			-- bar 1's only. EllesmereUI builds these caps in its apply at login.)
			r:AddonReady("EllesmereUI")
			for _, bar in ipairs(BARS) do
				local s = BarSettings(bar.key)
				if not s then return r:Abort("no EllesmereUI settings for " .. bar.key) end
				for _, side in ipairs({ "endCapLeft", "endCapRight" }) do
					local was = s[side]
					r:Keep(bar.key .. side, was == nil and "nil" or was)
					s[side] = true
				end
			end
			r:WaitFor("Reload, so EllesmereUI builds the end caps from its saved settings", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "caps", title = "the cap frames, found", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			r:Sleep(4)
			local p = select(2, BarSettings("MainBar"))
			p = p and p.db and p.db.profile
			if p then
				r:Log(("EUI profile: useForeverStyle %s, euiEndCaps %s, showEndCaps %s, foreverHideEndCaps %s, span %s/%s"):format(
					tostring(p.useForeverStyle), tostring(p.euiEndCaps), tostring(p.showEndCaps),
					tostring(p.foreverHideEndCaps), tostring(p.endCapSpanLeft), tostring(p.endCapSpanRight)))
			end
			for _, bar in ipairs(BARS) do
				local s = BarSettings(bar.key)
				r:Log(("%s saved: endCapLeft %s, endCapRight %s, endCapArt %s"):format(bar.key, tostring(s and s.endCapLeft),
					tostring(s and s.endCapRight), tostring(s and s.endCapArt)))
				local holder = _G[bar.holder]
				local host = FindCapHost(holder)
				caps[bar.key] = host
				local game = _G[bar.game]
				r:Log(("%s: follower %s, cap frame %s | game's %s %s"):format(bar.key, tostring(holder and holder:GetName()),
					Read(host), bar.game, Read(game)))
				if holder then
					for i, kid in ipairs({ holder:GetChildren() }) do
						r:Log(("  child %d: %s, %d regions, %d children, shown %s"):format(i, tostring(kid:GetName()),
							kid:GetNumRegions(), kid:GetNumChildren(), tostring(Plain(kid:IsShown()))))
					end
				end
				r:Verdict(host ~= nil and Plain(host:IsVisible()) == true,
					bar.key .. "'s cap frame found and showing")
			end
		end },
		{ key = "fade", title = "CineMode on, both rows off: the caps go with their bars", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			if not ns.IsCineModeOn() then
				r:Keep("cineTurnedOn", true)
				_G.Cinematic_ToggleCineMode()
			end
			local show = {}
			for _, item in ipairs(ns.COMBAT_SHOW) do
				show[item.key], show[ns.FollowKey(item.key)] = true, true
			end
			for _, bar in ipairs(BARS) do show[bar.row] = false end
			r:Set("handleFrames", true)
			r:Set("mouseover", false)
			r:Set("frameRules", {})
			r:Set("cineShow", show)
			ns.BumpSettings()
			for _, bar in ipairs(BARS) do
				local game = _G[bar.game]
				local host = caps[bar.key] or FindCapHost(_G[bar.holder])
				if not game or not host then
					r:Skip(bar.key .. ": game frame or cap frame missing (step 1)")
				else
					local down = r:WaitStable(function() return (Plain(game:GetAlpha()) or 1) < 0.02 end, 1, 15)
					r:Log(("%s after the fade (bar %s): game's %s %s | cap frame %s"):format(bar.key,
						tostring(down), bar.game, Read(game), Read(host)))
					r:Shot(bar.key .. " faded", { behind = host })
					if not down then
						r:Fail(bar.game .. " never reached 0, so the caps can't be judged")
					else
						local eff = Plain(host:GetEffectiveAlpha())
						r:Verdict(eff ~= nil and eff < 0.05, ("%s's caps with the bar at 0: effective alpha %s"):format(
							bar.key, tostring(eff)))
					end
				end
			end
			-- Back up: CineMode off, the bars return and the caps with them.
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			for _, bar in ipairs(BARS) do
				local game = _G[bar.game]
				local host = caps[bar.key]
				if game and host then
					local up = r:WaitStable(function() return (Plain(game:GetAlpha()) or 0) > 0.98 end, 1, 15)
					local eff = Plain(host:GetEffectiveAlpha())
					r:Log(("%s back up (bar %s): game's %s %s | cap frame %s"):format(bar.key, tostring(up), bar.game, Read(game), Read(host)))
					r:Verdict(up and eff ~= nil and eff > 0.95, ("%s's caps back with the bar: effective alpha %s"):format(bar.key, tostring(eff)))
				end
			end
		end },
	},
})

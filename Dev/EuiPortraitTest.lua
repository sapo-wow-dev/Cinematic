-- /cine debug euiportrait: EllesmereUI's 3D portraits fade with their frames
-- (Support/EllesmereUI.lua, FollowPortraits). A player's report (2026-12-19):
-- the face stayed up round a faded frame. Run q480f showed it and the way out;
-- this confirms the built fix on every unit frame a mage can put up.
--   1 set     3D portraits on EllesmereUI's unit frames (saved, put back
--             after), then a Reload so EllesmereUI builds the models
--   2 fade    shown, CineMode on: every face gone with its frame
--   3 again   retargeted (EllesmereUI writes its models back up): still gone
--   4 back    CineMode off: faces back with their frames
-- Into CinematicDB.euiPortraitTestLog. Dev copy only.
local _, ns = ...

local SETTINGS = { "cineShow", "frameRules", "mouseover", "handleFrames", "handleAddonFrames",
	"targetShow", "enemyShow", "friendlyShow" }
local UNITS = {
	{ key = "player", frame = "EllesmereUIUnitFrames_Player" },
	{ key = "target", frame = "EllesmereUIUnitFrames_Target" },
	{ key = "targettarget", frame = "EllesmereUIUnitFrames_TargetTarget" },
	{ key = "focus", frame = "EllesmereUIUnitFrames_Focus" },
	{ key = "focustarget", frame = "EllesmereUIUnitFrames_FocusTarget" },
}
local ROWS = { "player", "target", "tot", "focus" }
local KEYS = { "portraitMode", "portraitStyle", "showPortrait" }

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

-- The unit frames' live settings, in EllesmereUI's central saved table.
local function Profile()
	local sv = _G.EllesmereUIDB
	local active = sv and sv.profiles and sv.profiles[sv.activeProfile or "Default"]
	return active and active.addons and active.addons.EllesmereUIUnitFrames
end

local function Parts(unit)
	local frame = _G[unit.frame]
	local backdrop = frame and frame.Portrait and frame.Portrait.backdrop
	return frame, backdrop and backdrop._3d
end

local function Read(region)
	if not region then return "missing" end
	local alpha = region:GetAlpha()
	return ("alpha %s, visible %s"):format(Plain(alpha) == nil and "secret" or tostring(alpha),
		tostring(Plain(region:IsVisible())))
end

local function Setup(r)
	local show = {}
	for _, item in ipairs(ns.COMBAT_SHOW) do
		show[item.key], show[ns.FollowKey(item.key)] = true, true
	end
	for _, row in ipairs(ROWS) do show[row] = false end
	r:Set("handleFrames", true)
	r:Set("handleAddonFrames", true)
	r:Set("mouseover", false)
	r:Set("frameRules", {})
	r:Set("cineShow", show)
	-- (Targeting yourself keeps the target frames up by default, and an empty
	-- list falls back to that default: each row false. Runs q480f, q75db.)
	r:Set("targetShow", show)
	r:Set("enemyShow", show)
	r:Set("friendlyShow", show)
	ns.BumpSettings()
end

-- CineMode by the library's switch, then till the target frame's fade is over
-- (the player frame's alpha can be secret).
local function Faded(r, on)
	if not ns.TestSteps.Cine(r, on) then return false end
	local frame = _G[UNITS[2].frame]
	return r:WaitStable(function()
		local alpha = frame and Plain(frame:GetAlpha())
		if on then return alpha ~= nil and alpha < 0.02 end
		return alpha ~= nil and alpha > 0.98
	end, 1, 15)
end

-- Each unit's model against its frame, and one shot of them all. want: 0 gone,
-- 1 shown. A secret alpha is judged by the shot.
local function Check(r, when, want)
	r:Sleep(2)
	local frames = {}
	for _, unit in ipairs(UNITS) do
		local frame, model = Parts(unit)
		if not (frame and model and Plain(frame:IsVisible())) then
			r:Skip(("%s %s: frame %s, model %s"):format(unit.key, when, Read(frame), Read(model)))
		else
			frames[#frames + 1] = frame
			local f, m = Plain(frame:GetAlpha()), Plain(model:GetAlpha())
			local text = ("%s %s: frame %s | face %s"):format(unit.key, when, Read(frame), Read(model))
			if f == nil or m == nil then
				r:Log(text .. " (secret, judged by the shot)")
			elseif want == 0 then
				r:Verdict(f < 0.05 and m < 0.05, text)
			else
				r:Verdict(f > 0.95 and m > 0.95, text)
			end
		end
	end
	r:Shot(when, { behind = frames })
end

ns.TestKit.Define({
	name = "euiportrait",
	key = "euiPortraitTest",
	title = "EllesmereUI 3D portraits fade with their frames",
	about = "3D portraits on your EllesmereUI unit frames, then CineMode fades them: the faces must go too",
	settings = SETTINGS,
	files = { "Frames.lua", "Support/EllesmereUI.lua" },
	cineMode = true,
	gamepad = false,
	addons = { "EllesmereUI", "EllesmereUIUnitFrames" },
	needs = "WoW Forever, EllesmereUI's unit frames on, out of a fight, full health and power",
	putBack = function(extra)
		local p, said = Profile(), {}
		for _, unit in ipairs(UNITS) do
			local s = p and p[unit.key]
			for _, key in ipairs(KEYS) do
				local kept = extra[unit.key .. key]
				if s and kept ~= nil then
					if kept == "nil" then s[key] = nil else s[key] = kept end
					said[#said + 1] = unit.key .. " " .. key
				end
			end
		end
		if extra.cineTurnedOn == true and ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
		return "EllesmereUI portraits put back (" .. #said .. " settings), shown after a /reload"
	end,
	steps = {
		{ key = "set", title = "3D portraits on the unit frames (saved), then a Reload builds them", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			r:AddonReady("EllesmereUI")
			local p = Profile()
			if not p then return r:Abort("no EllesmereUI unit frame settings") end
			local want = { portraitMode = "3d", portraitStyle = "attached", showPortrait = true }
			for _, unit in ipairs(UNITS) do
				local s = p[unit.key]
				if not s then
					r:Log("no EllesmereUI settings for " .. unit.key)
				else
					for key, value in pairs(want) do
						local was = s[key]
						r:Keep(unit.key .. key, was == nil and "nil" or was)
						s[key] = value
					end
				end
			end
			r:WaitFor("Reload, so EllesmereUI builds the 3D portraits", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "fade", title = "shown, then CineMode on: every face goes with its frame", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			r:Sleep(3)
			Setup(r)
			r:WaitFor("Click Target and focus yourself", { buttons = { { kind = "targetfocus" } },
				check = function() return ns.Flag(UnitExists("target")) and ns.Flag(UnitExists("focus")) end })
			if not ns.IsCineModeOn() then r:Keep("cineTurnedOn", true) end
			Faded(r, false)
			Check(r, "shown", 1)
			r:Verdict(Faded(r, true), "the target frame faded")
			Check(r, "faded", 0)
		end },
		{ key = "again", title = "retargeted: EllesmereUI writes its models up, they stay gone", run = function(r)
			Setup(r)
			Faded(r, true)
			r:WaitFor("Click Retarget yourself", { events = { "PLAYER_TARGET_CHANGED" },
				filter = function() return ns.Flag(UnitExists("target")) end, buttons = { { kind = "retarget" } } })
			Check(r, "retargeted", 0)
		end },
		{ key = "back", title = "CineMode off: the faces come back", run = function(r)
			Setup(r)
			r:Verdict(Faded(r, false), "the target frame back")
			Check(r, "back", 1)
		end },
	},
})

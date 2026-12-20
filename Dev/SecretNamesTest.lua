-- /cine debug secretnames: which frames and regions answer a SECRET name (audit
-- Tools/audits/2026-12-19-secret-names.md, step 7; ledger Tools/tests/secret-names.md).
-- A player's v2.1.67 stopped on a detached part's secret GetDebugName (B103). Every frame
-- and its regions is asked for GetName and GetDebugName, out of a fight and in one, and each
-- secret one is logged with what it hangs off, whether it's on UIParent and whether it
-- ignores its parent's alpha. CineMode stays on, so fading runs through the fixed reads.
-- One thing to do: fight a mob. Into CinematicDB.secretNamesTestLog. Dev copy only.
local _, ns = ...

local PER_SLICE, MAX_LINES = 500, 60

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end

-- The first ancestor with a plain debug name.
local function Under(object)
	local parent, depth = object.GetParent and object:GetParent(), 1
	while parent and depth < 30 do
		if not ns.Reachable(parent) then return "a locked frame" end
		local name = ns.DebugName(parent)
		if name then return ("%s (%d up)"):format(name, depth) end
		parent, depth = parent:GetParent(), depth + 1
	end
	return "nothing named"
end

local function Flag(object, method)
	local get = object[method]
	if not get then return "-" end
	local value = get(object)
	if Secret(value) then return "secret" end
	return tostring(value)
end

local function Sweep(r, when)
	local count = { frames = 0, regions = 0, name = 0, debug = 0, locked = 0, failed = 0, lines = 0 }
	local function Look(object, kind)
		count[kind] = count[kind] + 1
		if not ns.Reachable(object) then count.locked = count.locked + 1 return end
		local ok, _, hiddenName = pcall(ns.Name, object)
		local ok2, _, hiddenDebug = pcall(ns.DebugName, object)
		if not (ok and ok2) then count.failed = count.failed + 1 end
		hiddenName, hiddenDebug = ok and hiddenName, ok2 and hiddenDebug
		if not (hiddenName or hiddenDebug) then return end
		if hiddenName then count.name = count.name + 1 end
		if hiddenDebug then count.debug = count.debug + 1 end
		if count.lines < MAX_LINES then
			count.lines = count.lines + 1
			local fine, text = pcall(function()
				local parent = object:GetParent()
				return ("%s %s: secret%s%s, under %s, on UIParent %s, ignores parent alpha %s, shown %s"):format(when,
					tostring(object:GetObjectType()), hiddenName and " GetName" or "", hiddenDebug and " GetDebugName" or "",
					Under(object), tostring(parent == UIParent), Flag(object, "IsIgnoringParentAlpha"), Flag(object, "IsShown"))
			end)
			r:Log(fine and text or (when .. " a secret one that can't be described: " .. tostring(text)))
		end
	end
	local frame, seen = EnumerateFrames(), 0
	while frame do
		Look(frame, "frames")
		if ns.Reachable(frame) and frame.GetRegions then
			local ok, regions = pcall(function() return { frame:GetRegions() } end)
			for _, region in ipairs(ok and regions or {}) do Look(region, "regions") end
		end
		seen = seen + 1
		if seen % PER_SLICE == 0 then r:Sleep(0.05) end
		frame = EnumerateFrames(frame)
	end
	r:Log(("%s totals: %d frames, %d regions; secret GetName %d, secret GetDebugName %d; locked %d, failed %d; in a fight at the end %s"):format(
		when, count.frames, count.regions, count.name, count.debug, count.locked, count.failed,
		tostring(InCombatLockdown() and true or false)))
	r:Verdict(count.frames > 100, ("%s: swept %d frames"):format(when, count.frames))
end

ns.TestKit.Define({
	name = "secretnames",
	key = "secretNamesTest",
	title = "Secret frame names",
	about = "which frames keep their name secret, out of a fight and in one; you fight one mob",
	needs = "A mob to fight (EllesmereUI on)",
	addons = { "EllesmereUI", "EllesmereUIUnitFrames" },
	cineMode = true,
	files = { "Checks.lua", "FadeDetached.lua", "Frames.lua" },
	context = function()
		local loaded = {}
		for _, name in ipairs({ "MiniAuras", "MiniCC" }) do
			loaded[#loaded + 1] = name .. " " .. tostring(ns.AddOnLoaded(name) and true or false)
		end
		return table.concat(loaded, ", ")
	end,
	steps = {
		{ key = "calm", title = "names out of a fight", proven = "secretnames qb3e2: 111 secret debug names, no GetName", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("still in a fight") end
			Sweep(r, "calm")
		end },
		{ key = "fight", title = "names in a fight", proven = "secretnames qb3e2: 21 secret debug names, no GetName", run = function(r)
			if not ns.TestSteps.Need(r, "fight") then return r:Skip("no fight") end
			r:Sleep(3) -- (auras and plates of the fight made)
			Sweep(r, "fight")
		end },
	},
})

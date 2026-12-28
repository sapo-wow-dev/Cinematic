-- A faded frame let go (its page's Show in off, its fading stopped) with parts
-- that ignore its alpha faded with it (FadeDetached.lua ns.LetGoDetached), every
-- state (the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/detachedletgomatrix.lua [forever|retail] < /dev/null
-- A part (its own alpha 0.8) in a managed frame hidden, half way or up. outer:
-- that frame alone, or inside another managed one, itself faded or up. part:
-- reachable, or refusing our code as it's let go (a fight). Each cell: the
-- part's alpha as its frame is let go (now), once the fight is over (later),
-- and with the outer frame up too (outerup). The rule: its own alpha back once
-- no managed frame over it is faded, never an error.
-- (Before: it stayed at the faded alpha till a reload.)
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local now, timers = 1000, {}
rawset(_G, "GetTime", function() return now end)
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
-- luacheck: pop
local function Name(alpha)
	if math.abs(alpha - 0.8) < 0.001 then return "own" end
	if alpha < 0.001 then return "gone" end
	return ("%.2f"):format(alpha)
end
local function Frame(parent, ignoring)
	local f = wow.CreateFrame("Frame", nil, parent)
	local s = { alpha = 1, refusing = false }
	rawset(f, "GetAlpha", function() return s.alpha end)
	rawset(f, "SetAlpha", function(_, a)
		if s.refusing then error("forbidden object") end
		s.alpha = a
	end)
	rawset(f, "IsForbidden", function() return s.refusing end)
	rawset(f, "GetParent", function() return parent end)
	rawset(f, "GetRegions", function() end)
	rawset(f, "GetChildren", function() return s.child end)
	rawset(f, "IsIgnoringParentAlpha", function() return ignoring or false end)
	rawset(f, "GetEffectiveAlpha", function()
		return s.alpha * (not ignoring and parent ~= UIParent and parent:GetEffectiveAlpha() or 1)
	end)
	return f, s
end
local function Entry(frame, group)
	local entry = { frame = frame, alpha = 1, baseAlpha = 1, applied = 1, group = group, name = group .. "Frame" }
	table.insert(ns.managed, entry)
	return entry
end
local function Fade(entry, alpha)
	for _ = 1, 2 do
		now = now + 1
		ns.SetEntryAlpha(entry, alpha)
	end
end
local AT = { hidden = 0, half = 0.5, up = 1 }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "detached-letgo",
	fixed = { client = client },
	dims = {
		{ "frame", { "hidden", "half", "up" } },
		{ "outer", { "none", "up", "hidden" } },
		{ "part", { "reachable", "refusing" } },
	},
	cell = function(c)
		wipe(ns.managed)
		wipe(timers)
		local outer, outerState, outerEntry
		if c.outer ~= "none" then
			outer, outerState = Frame(UIParent)
			outerEntry = Entry(outer, "cineletgoouter")
		end
		local frame, frameState = Frame(outer or UIParent)
		if outerState then outerState.child = frame end
		local part, partState = Frame(frame, true)
		frameState.child, partState.alpha = part, 0.8
		local entry = Entry(frame, "cineletgo")
		if outerEntry then Fade(outerEntry, AT[c.outer]) end
		Fade(entry, AT[c.frame])
		partState.refusing = c.part == "refusing"
		if not pcall(ns.RemoveGroupFrames, "cineletgo") then return "error" end
		local out = "now=" .. Name(partState.alpha)
		partState.refusing = false
		wow.Fire("PLAYER_REGEN_ENABLED")
		for i = 1, #timers do timers[i]() end
		out = out .. " later=" .. Name(partState.alpha)
		if outerEntry then
			Fade(outerEntry, 1)
			out = out .. " outerup=" .. Name(partState.alpha)
		end
		return out
	end,
	pins = {
		{ "outer=none part=reachable", "now=own later=own" },
		{ "outer=up part=reachable", "now=own later=own outerup=own" },
		-- (Still under a hidden frame: gone with that one, back with it.)
		{ "outer=hidden part=reachable", "now=gone later=gone outerup=own" },
		-- (Refusing: left as it was, no error, back once the fight is over.)
		{ "frame=hidden outer=none part=refusing", "now=gone later=own" },
		{ "frame=half outer=none part=refusing", "now=0.40 later=own" },
		{ "frame=up outer=none part=refusing", "now=own later=own" },
		{ "frame=hidden outer=up part=refusing", "now=gone later=own outerup=own" },
		{ "frame=half outer=up part=refusing", "now=0.40 later=own outerup=own" },
		{ "frame=up outer=up part=refusing", "now=own later=own outerup=own" },
		{ "outer=hidden part=refusing", "now=gone later=gone outerup=own" },
	},
})

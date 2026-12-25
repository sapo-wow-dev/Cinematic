-- Range Vision's small fixes of 2026-12-12 (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-12-range-small-ones.md):
--   python -I Tools/offline/run.py Tools/offline/rangesmallmatrix.lua [forever|retail] < /dev/null
-- range-off-test: the Style page's Test started or stopped with Range Vision on
--   or off: do its frames run after it.
-- range-log: a target and a walk in and out: lines in the log, by its detail.
-- range-yards: an attack's yards in the pick list: the game's, or the ones you set.
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, Answer, Run = env.ns, env.Answer, env.Run
ns.IsCineModeOn = function() return false end
env.EventMode()

local function Page(on)
	ns.db.handleRangeHint = on
	ns.BumpSettings()
	ns.RangeHintRefresh()
	ns.RangeLooksRefresh()
end
Matrix.Run({
	name = "range-off-test", fixed = { client = client },
	dims = { { "page", { "on", "off" } }, { "press", { "hint stop", "hint start", "looks stop", "looks start" } } },
	cell = function(c)
		Page(true)
		env.Target(false)
		env.Only("rangeLookTrail:chevrons")
		ns.RangeHintPickSpell(116)
		ns.RangeHintRefresh()
		Run(3)
		Page(c.page == "on")
		Run(1)
		env.RH.frame:SetScript("OnUpdate", nil)
		env.RL.driver:Hide()
		if c.press == "hint stop" then env.RH.Demo(0)
		elseif c.press == "hint start" then env.RH.Demo(5)
		else env.RL.Test(c.press == "looks start") end
		local runs = env.RH.frame:GetScript("OnUpdate") ~= nil or env.RL.driver:IsShown()
		env.RH.Demo(0)
		env.RL.Test(false)
		return runs and "runs" or "at rest"
	end,
	-- (On: a stop runs once more, to take the Test's look down.)
	expect = function(c) return c.page == "on" and "runs" or "at rest" end,
})

local detail, lines = false, 0
ns.LogDetailOn = function() return detail end
local log = ns.Log
ns.Log = function(what, ...)
	if what == "range" then lines = lines + 1 end
	return log(what, ...)
end
Matrix.Run({
	name = "range-log", fixed = { client = client },
	dims = { { "detail", { "on", "off" } } },
	cell = function(c)
		Page(true)
		env.Target(false)
		Run(1)
		detail, lines = c.detail == "on", 0
		Answer(116, false, true)
		env.Target(true)
		Run(2)
		Answer(116, true)
		Run(2)
		env.Target(false)
		Run(1)
		return lines > 0 and "lines" or "none"
	end,
	expect = function(c) return c.detail == "on" and "lines" or "none" end,
})

Matrix.Run({
	name = "range-yards", fixed = { client = client },
	dims = { { "set", { "none", 20 } } },
	cell = function(c)
		ns.db.rangeSpellYards = nil
		if c.set ~= "none" then ns.RangeYards.Set(116, c.set) end
		local out = "none"
		for _, each in ipairs(ns.RangeHintChoices("You")) do
			if each.spell == 116 and each.value == 116 then out = each.text .. " " .. tostring(each.yards) end
		end
		ns.db.rangeSpellYards = nil
		return out
	end,
	expect = function(c) return c.set == "none" and "Frostbolt 30" or "Frostbolt 20" end,
})

-- Range Vision's ripple: the arrival's ring that waits for the one going out,
-- and what ends it (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-range-ripple-leftover.md):
--   python -I Tools/offline/run.py Tools/offline/rangeripplematrix.lua [forever|retail] < /dev/null
-- In range as a ring is in its first or second half, then: nothing, the enemy
-- dies, the target cleared, another enemy in range, the page off and on again.
-- Each cell: whether a ring starts after that.
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, Run, Answer = env.ns, env.Run, env.Answer
env.AsBefore()
ns.IsCineModeOn = function() return false end
env.EventMode()

Matrix.Run({
	name = "range-ripple", fixed = { client = client },
	dims = { { "half", { "first", "second" } }, { "then", { "nothing", "dies", "cleared", "another", "off" } } },
	cell = function(c)
		ns.db.handleRangeHint = true
		env.Target(false)
		env.Only("rangeLookRippleYou")
		ns.RangeHintPickSpell(116)
		ns.RangeHintRefresh()
		Run(4)
		Answer(116, false, true)
		env.Target(true)
		-- (To the ring wanted: just started, or past its half.)
		local len, last = nil, 0
		for _ = 1, 400 do
			Run(0.02, 0.02)
			local left = env.RL.State().rippleYou
			if left > last then len = left end -- (a ring's start: its whole length)
			last = left
			if len and left > 0 and (c.half == "first" and left > len * 0.8
				or c.half == "second" and left < len * 0.4) then break end
		end
		Answer(116, true)
		Run(0.06, 0.02)
		if c["then"] == "dies" then env.target.dead = true env.wow.Fire("UNIT_HEALTH", "target")
		elseif c["then"] == "cleared" then env.Target(false)
		elseif c["then"] == "another" then env.Target(true)
		elseif c["then"] == "off" then
			ns.db.handleRangeHint = false
			ns.BumpSettings() ns.RangeHintRefresh() ns.RangeLooksRefresh()
			Run(0.3)
			ns.db.handleRangeHint = true
			ns.BumpSettings() ns.RangeHintRefresh() ns.RangeLooksRefresh()
		end
		local started = 0
		last = env.RL.State().rippleYou
		for _ = 1, 150 do
			Run(0.02, 0.02)
			local now = env.RL.State().rippleYou
			if now > last + 0.001 then started = started + 1 end
			last = now
		end
		env.target.dead = false
		return started > 0 and "a ring starts" or "none"
	end,
	expect = function(c)
		return c.half == "second" and c["then"] == "nothing" and "a ring starts" or "none"
	end,
})

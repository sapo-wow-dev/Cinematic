-- A player frame fading out under secret health, in the cheap steps (fix card
-- Tools/audits/2026-12-29-secret-fade-steps.md): secretease.lua's whole walk of states as a matrix, run per cell:
--   python -I Tools/offline/run.py Tools/offline/secretfadematrix.lua < /dev/null
-- frame: the game's, or an addon's own (its alpha put back every frame). passes: every one whole, or the steps in
-- between as the tick runs them. Its answer: what failed, and whether such fades went on in the steps.
-- luacheck: push ignore 111 112 113
local lua = os.getenv("CINE_LUA") or "lua5.1"
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "secret-fade",
	dims = { { "frame", { "game", "own" } }, { "passes", { "whole", "steps" } } },
	cell = function(c)
		local mode = (c.frame == "own" and "own" or "") .. (c.passes == "steps" and "steps" or "")
		local pipe = io.popen(lua .. " Tools/offline/secretease.lua " .. mode)
		local failed, passed, stepped = {}, 0, c.passes == "whole" and "whole" or "never stepped"
		for line in pipe:lines() do
			if line:find("^PASS ") then
				passed = passed + 1
				-- (Said outright: the walk from before the steps mode says nothing of it.)
				if line:find("fades under secret health went on in the steps", 1, true) then stepped = "stepped" end
			elseif line:find("^FAIL ") and not line:find("fades under secret health went on in the steps", 1, true) then
				failed[#failed + 1] = line:sub(6)
			end
		end
		pipe:close()
		if passed < 40 then return "didn't run through" end
		return #failed == 0 and "right, " .. stepped or table.concat(failed, "; ")
	end,
	pins = { { "passes=whole", "right, whole" }, { "passes=steps", "right, stepped" } },
})
-- luacheck: pop

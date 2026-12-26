-- Roll Vision's Move (its page's button, and Edit Mode) with Style loaded or
-- left out (Load Style off): the controls round the sample drops come up
-- either way, the picked side marked and only it, and close again. They were
-- drawn with Style's ns.RoundBox alone: an error, and no controls (2026-12-26).
--   python -I Tools/offline/run.py Tools/offline/rollmoveleftout.lua [forever|retail]
-- Each state its own load in its own process. PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 143
local LUA = os.getenv("CINE_LUA") or "lua5.1"
local client, state = ...
client = client or "forever"

if not state then
	local failed = false
	for _, each in ipairs({ "in", "out" }) do
		local pipe = io.popen(("%s Tools/offline/rollmoveleftout.lua %s %s 2>&1"):format(LUA, client, each))
		local out = pipe:read("*a")
		pipe:close()
		io.write(out)
		if out:find("FAIL ", 1, true) or not out:find("DONE " .. each, 1, true) then failed = true end
	end
	print(failed and "FAILED" or "ALL PASS")
	os.exit(failed and 1 or 0)
end

local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	CinematicDB = { rollWindow = true, loadStyle = state == "in" }
end)
local function Check(ok, text)
	print(("%s Style %s: %s"):format(ok and "PASS" or "FAIL", state, text))
end
Check((ns.RoundBox ~= nil) == (state == "in"), "its code is " .. (state == "in" and "loaded" or "left out"))

local ok, err = pcall(ns.RollMove)
Check(ok, "Move, no error" .. (ok and "" or ": " .. tostring(err)))
local bar = _G.CinematicRollsMove
Check(ns.RollHeld() == "move" and bar ~= nil and bar:IsShown() and bar.outline:IsShown(), "the controls are up")
if ok and bar and state == "out" then
	-- (Drawn without Style: each has its plain back; of the sides only the picked one's shows.)
	Check(bar.plainBack ~= nil and bar.outline.plainBack ~= nil and bar.done.plainBack ~= nil, "the plain backs are drawn")
	for _, place in ipairs({ "left", "right" }) do
		for _, button in ipairs(bar.sides) do
			if button.value == place then button:GetScript("OnClick")(button) end
		end
		local lit = {}
		for _, button in ipairs(bar.sides) do
			if button.plainBack and button.plainBack:IsShown() then lit[#lit + 1] = button.value end
		end
		Check(#lit == 1 and lit[1] == place, ("%s picked, lit: %s"):format(place, table.concat(lit, ",")))
	end
end
if ok and bar then
	Check(pcall(ns.RollMove) and ns.RollHeld() == nil and not bar:IsShown(), "Move again closes them")
end
print("DONE " .. state)
-- luacheck: pop

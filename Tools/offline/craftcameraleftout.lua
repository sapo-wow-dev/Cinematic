-- Craft Vision with Cameras loaded or left out (Load Cameras off): a craft
-- plays either way, its camera only with Cameras in. PlayCameraScript has a
-- stand-in in Modules.lua, so asking for it didn't tell, and the next call
-- (ns.SceneScriptPlaying) errored at every craft (2026-12-26).
--   python -I Tools/offline/run.py Tools/offline/craftcameraleftout.lua [forever|retail]
-- Each state its own load in its own process. PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 143
local LUA = os.getenv("CINE_LUA") or "lua5.1"
local client, state = ...
client = client or "forever"

if not state then
	local failed = false
	for _, each in ipairs({ "in", "out" }) do
		local pipe = io.popen(("%s Tools/offline/craftcameraleftout.lua %s %s 2>&1"):format(LUA, client, each))
		local out = pipe:read("*a")
		pipe:close()
		io.write(out)
		if out:find("FAIL ", 1, true) or not out:find("DONE " .. each, 1, true) then failed = true end
	end
	print(failed and "FAILED" or "ALL PASS")
	os.exit(failed and 1 or 0)
end

local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	CinematicDB = { craftVision = true, loadCameras = state == "in" }
end)
local function Check(ok, text)
	print(("%s Cameras %s: %s"):format(ok and "PASS" or "FAIL", state, text))
end
Check((ns.SceneScriptPlaying ~= nil) == (state == "in"), "their code is " .. (state == "in" and "loaded" or "left out"))
Check(ns.Setting("craftVision") and ns.Setting("craftVisionCamera"), "Craft Vision and its Camera are on")

C_TradeSkillUI = { GetProfessionInfoByRecipeID = function() return { parentProfessionID = 171, professionID = 1171 } end }
UnitCastingInfo = function() return "Craft", nil, nil, 0, 3000 end
GetCameraZoom = function() return 8 end
IsMounted, UnitOnTaxi = function() return false end, function() return false end
local played = 0
ns.PlayCameraScript = state == "in" and function() played = played + 1 return true end or ns.PlayCameraScript

local heard = 0
for _, frame in ipairs(wow.frames) do
	local handler = frame._events and frame._events.TRADE_SKILL_CRAFT_BEGIN and frame._scripts.OnEvent
	if handler then
		heard = heard + 1
		local ok, err = pcall(handler, frame, "TRADE_SKILL_CRAFT_BEGIN", 3275)
		Check(ok, "a craft, no error" .. (ok and "" or ": " .. tostring(err)))
	end
end
Check(heard > 0, "the craft is heard")
Check(played == (state == "in" and 1 or 0), ("the camera plays %d times"):format(played))
print("DONE " .. state)
-- luacheck: pop

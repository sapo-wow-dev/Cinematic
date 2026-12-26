-- A plate's look refreshed with Questie's or EnhanceQoL's quest mark on it,
-- Visions loaded or left out (Load Visions off): the mark's frame is made to
-- hold theirs either way, so its look and size (Visions' code) need stand-ins
-- in Modules.lua. ns.SizeQuestMark had none: an error per refresh.
--   python -I Tools/offline/run.py Tools/offline/questmarkleftout.lua [forever|retail]
-- Each state its own load in its own process. PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 143
local LUA = os.getenv("CINE_LUA") or "lua5.1"
local client, state = ...
client = client or "forever"

if not state then
	local failed, passed = false, 0
	for _, each in ipairs({ "in", "out" }) do
		local pipe = io.popen(("%s Tools/offline/questmarkleftout.lua %s %s 2>&1"):format(LUA, client, each))
		local out = pipe:read("*a")
		pipe:close()
		io.write(out)
		for _ in out:gmatch("PASS ") do passed = passed + 1 end
		if out:find("FAIL ", 1, true) or not out:find("DONE " .. each, 1, true) then failed = true end
	end
	print(failed and "FAILED" or ("ALL PASS (%d)"):format(passed))
	os.exit(failed and 1 or 0)
end

local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	if state == "out" then CinematicDB = { loadVisions = false } end
end)
local function Check(ok, text)
	print(("%s Visions %s: %s"):format(ok and "PASS" or "FAIL", state, text))
end
-- (Left out for real: the code that draws a mark isn't there.)
Check((ns.QuestMarkSize == nil) == (state == "out"), "its code is " .. (state == "out" and "left out" or "loaded"))

local up
ns.AddonUp = function(name) return name == up end
ns.Reachable = function(frame) return frame ~= nil end

local function Plate()
	local plate = CreateFrame("Frame")
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.healthBar = CreateFrame("Frame", nil, plate.UnitFrame)
	plate.UnitFrame.healthBar:SetSize(100, 10)
	return plate
end

-- EnhanceQoL's: a texture on the plate's unit frame.
do
	local plate = Plate()
	local mark = plate.UnitFrame:CreateTexture()
	ns.plateQuestMarks.Start({ setting = "eqolMoveIcons", floats = true, find = function() return mark end })
	ns.plateQuestMarks.Find(plate)
	local ok, err = pcall(ns.RefreshPlateLook, plate)
	Check(ok, "EnhanceQoL's mark, no error" .. (ok and "" or ": " .. tostring(err)))
	Check(mark:GetParent() ~= plate.UnitFrame and mark:GetParent():GetParent() == plate, "EnhanceQoL's mark held")
	ns.plateQuestMarks.up = false
end

-- Questie's: a frame on the plate.
do
	up = "Questie"
	local plate = Plate()
	local theirs = CreateFrame("Frame", nil, plate)
	theirs.lastIcon, theirs.Icon = 1, theirs:CreateTexture()
	theirs:Show()
	plate.GetChildren = function() return plate.UnitFrame, theirs end
	Check(ns.FindQuestieIconNow(plate) == theirs, "Questie's icon found")
	local ok, err = pcall(ns.RefreshPlateLook, plate)
	Check(ok, "Questie's icon, no error" .. (ok and "" or ": " .. tostring(err)))
end
print("DONE " .. state)
-- luacheck: pop

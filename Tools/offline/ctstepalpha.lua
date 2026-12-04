-- Combat Text Style's numbers as they climb (Style/CombatTextStyle.lua Step),
-- offline (Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/ctstepalpha.lua [forever|retail] < /dev/null
-- 2026-12-03, fights: a number's alpha is set only as it changes (held at 1
-- till its fade), not every frame. Sample numbers (hits, crits, a miss's word)
-- spawned a few frames apart on a plate, run frame by frame old
-- (ns.perfOld.ctStep: every frame) and new: every number's alpha the same
-- after every frame, and fewer SetAlpha calls.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 1000
local alphaSets = 0
local wow
local ns
ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stub)
	GetTime = function() return now end
	issecretvalue = function() return false end
	local M = stub.Methods
	local Set = M.SetAlpha
	M.SetAlpha = function(self, a)
		if rawget(self, "_ctNumber") then alphaSets = alphaSets + 1 end
		rawset(self, "_a", a)
		if Set then return Set(self, a) end
	end
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

ns.db.styleGeneral, ns.db.combatTextStyle, ns.db.combatTextNumbers = true, true, true
ns.db.combatTextDamageBy = "ours"
ns.BumpSettings()

local holders = {}
for _, frame in ipairs(wow.frames) do
	if frame._parent == WorldFrame then holders[#holders + 1] = frame end
end
local function Frame()
	now = now + 0.02
	for _, frame in ipairs(holders) do
		local update = frame._scripts and frame._scripts.OnUpdate
		if update then pcall(update, frame, 0.02) end
	end
end
local plate = CreateFrame("Frame", nil, UIParent)

local IDS = { "swing", "swingCrit", "spell", "spellCrit", "miss" }
local function Run(old)
	ns.perfOld = old and { ctStep = true } or nil
	alphaSets = 0
	local numbers, frames = {}, {}
	for step = 1, 200 do
		if step % 15 == 1 and step < 120 then
			local id = IDS[(math.floor(step / 15) % #IDS) + 1]
			local ok, number = pcall(ns.CombatTextSample, plate, id)
			if ok and number then
				rawset(number, "_ctNumber", true)
				numbers[#numbers + 1] = number
			end
		end
		Frame()
		local snap = {}
		for i, number in ipairs(numbers) do
			snap[i] = ("%s %.4f"):format(tostring(number:IsShown()), rawget(number, "_a") or -1)
		end
		frames[step] = table.concat(snap, "|")
	end
	ns.perfOld = nil
	for _ = 1, 200 do Frame() end -- (all retired)
	return frames, alphaSets, #numbers
end

local oldFrames, oldSets, made = Run(true)
local newFrames, newSets = Run(false)
Check("numbers made", made >= 6, made)
local same, first = 0, nil
for step = 1, #oldFrames do
	if oldFrames[step] == newFrames[step] then same = same + 1 elseif not first then first = step end
end
Check("every number's alpha the same every frame, old and new", same == #oldFrames,
	("%d of %d frames, first apart %s"):format(same, #oldFrames, tostring(first)))
Check("fewer alpha sets (only as it fades)", newSets < oldSets * 0.6, ("%d, old %d"):format(newSets, oldSets))
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end

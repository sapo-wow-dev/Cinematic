-- Text on You (Style/SelfTextStyle.lua) HideGame: the game's CombatText alpha stored with no secret check
-- (Group D hit of Tools/offline/secretlint.py, "Style/SelfTextStyle.lua store 1"), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/selftextalphasecret.lua [forever|retail] < /dev/null
-- Rule forever.alpha.secret-sticks: a frame's alpha, once set from a secret, reads secret from then on. That the
-- game ever does it to CombatText is NOT KNOWN. A secret alpha is not stored (issecretvalue asked, nothing used it,
-- one 'safety' line); the frame is hidden as before and put back at 1 (the fallback the old code had for no copy).
-- A plain alpha is stored and put back as it was (0.6 -> 0, -> 0.6).
-- LIMIT: plain Lua cannot make a boolean test of a secret raise, so the tripwire is Secret.asked.
local client = arg and arg[1] or "forever"
local Secret = dofile("Tools/offline/secretstandin.lua")
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	Secret.Install()
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Cell(case, outcome) print(("CELL selftextalphasecret | client=%s case=%s: %s"):format(client, case, outcome)) end

local safetyLines = {}
do
	local realLog = ns.Log
	ns.Log = function(category, text)
		if category == "safety" then safetyLines[#safetyLines + 1] = tostring(text) end
		return realLog(category, text)
	end
end

local function UpvalueOf(fn, wanted)
	for i = 1, 80 do
		local name, value = debug.getupvalue(fn, i)
		if not name then return nil end
		if name == wanted then return value end
	end
end
local Refresh = UpvalueOf(ns.RefreshSelfTextStyle, "Refresh")
local HideGame = Refresh and UpvalueOf(Refresh, "HideGame")
Check("setup: HideGame found", type(HideGame) == "function")
if type(HideGame) ~= "function" then print("1 failed") os.exit(1) end

-- The game's CombatText: a frame with an alpha we can make secret.
local ct = CreateFrame("Frame")
ct.alpha, ct.sets = 1, {}
ct.SetAlpha = function(self, a) self.alpha = a self.sets[#self.sets + 1] = a end
ct.GetAlpha = function(self) return self.alpha end
rawset(_G, "CombatText", ct)

-- 1. a plain alpha: stored, hidden, put back as it was.
ct.alpha = 0.6
HideGame(true)
Check("1 plain: hidden at 0", ct.alpha == 0)
HideGame(false)
Check("1 plain: put back as it was", ct.alpha == 0.6, ct.alpha)
Cell("plain 0.6", ct.alpha == 0.6 and "put back" or "changed")

-- 2. a secret alpha: not stored, asked about, hidden, put back at the fallback 1.
local SECRET = Secret.New("number")
ct.alpha = SECRET
Secret.Reset()
local ok, err = pcall(HideGame, true)
Check("2 secret: no error hiding", ok, ok and nil or tostring(err):match("^[^\n]*"))
Check("2 secret: issecretvalue asked about the alpha", (Secret.asked[SECRET] or 0) > 0)
Check("2 secret: nothing used it", Secret.touches == 0, Secret.touches .. " uses")
Check("2 secret: hidden at 0", ct.alpha == 0)
ok, err = pcall(HideGame, false)
Check("2 secret: no error putting back", ok, ok and nil or tostring(err):match("^[^\n]*"))
Check("2 secret: put back at 1, not at the secret", ct.alpha == 1, Secret.Is(ct.alpha) and "the secret" or ct.alpha)
Cell("secret", Secret.asked[SECRET] and ct.alpha == 1 and "skipped" or "used")

-- 3. the skip's log: once, under 'safety'.
local lines = 0
for _, line in ipairs(safetyLines) do
	if line:find("Text on You game alpha", 1, true) == 1 then lines = lines + 1 end
end
Check("3 one 'safety' line", lines == 1, lines .. " lines")

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end

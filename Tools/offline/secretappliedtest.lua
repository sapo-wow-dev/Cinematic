-- A hooked addon frame whose alpha was set secret, then set plain (offline, Lua 5.1 via
-- Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/secretappliedtest.lua [forever|retail] < /dev/null
-- 2026-12-14, a player: "arithmetic on a secret number value", Frames.lua:814 (v2.1.56/57), the
-- own SetAlpha hook. Cause: entry.applied = set stored the secret alpha, ApplyAlpha left it there
-- (secret alpha at full, secretOwn), and the next hook call with a plain alpha did
-- math.abs(alpha - entry.applied). Same read in TakeOwnAlpha (Frames.lua:342) and
-- ReapplyIfChanged (591). Plain Lua can't make arithmetic on a secret error, so the stand-in
-- secret errors on every operator. PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local function Refuse() error("a secret was used", 2) end
local SECRET = setmetatable({}, { __tostring = Refuse, __concat = Refuse, __eq = Refuse, __lt = Refuse,
	__le = Refuse, __add = Refuse, __sub = Refuse, __mul = Refuse, __div = Refuse, __unm = Refuse })
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	issecretvalue = function(value) return rawequal(value, SECRET) end
	hooksecurefunc = function(a, b, c)
		if type(a) == "table" and type(b) == "string" and type(c) == "function" then
			local old = a[b]
			a[b] = function(...)
				local r = { old(...) }
				c(...)
				return unpack(r)
			end
		end
	end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- A frame whose alpha reads back as set, the way a game frame's does.
local function Hooked()
	local frame = wow.CreateFrame("Frame", nil, UIParent)
	local alpha = 1
	frame.SetAlpha = function(_, a) alpha = a end
	frame.GetAlpha = function() return alpha end
	local entry = { frame = frame, group = "addon:test", name = "SecretAppliedTest", alpha = 1, baseAlpha = 1,
		ownAlpha = true }
	ns.managed[#ns.managed + 1] = entry
	ns.HookGameTile(entry)
	entry.gameTile = nil -- (a hooked addon frame, not a game tile)
	return frame, entry
end

-- 1. The reported error: secret set, then plain.
local frame, entry = Hooked()
local ok, err = pcall(frame.SetAlpha, frame, SECRET)
Check("a secret alpha set: no error", ok, err)
local okPlain, errPlain = pcall(frame.SetAlpha, frame, 0.5)
Check("then a plain alpha set: no error (Frames.lua:814)", okPlain, errPlain)
Check("applied is never a secret", not rawequal(entry.applied, SECRET))

-- 2. A secret alpha set, the addon frame then read back plain: ApplyAlpha's own-alpha read (342).
local frame2 = Hooked()
pcall(frame2.SetAlpha, frame2, SECRET)
frame2.GetAlpha = function() return 0.5 end
local ok2, err2 = pcall(ns.OnOwnBoolAlpha, frame2)
Check("a plain read after a secret set: no error (Frames.lua:342)", ok2, err2)

-- 3. Plain values still follow as before.
local frame3, entry3 = Hooked()
pcall(frame3.SetAlpha, frame3, 0.4)
Check("a plain alpha is still taken as the base", entry3.baseAlpha == 0.4, entry3.baseAlpha)

print(fails == 0 and "ALL PASS" or ("FAILS: " .. fails))
os.exit(fails == 0 and 0 or 1)

-- The frame picker behind /cine add (Frames.lua, GetTopLevelFrameUnderCursor, reached through
-- ns.AddUnderMouse with no name and nothing under the mouse): the smallest named, shown top-level
-- frame the cursor is over, with a candidate's size secret (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/framepicksecret.lua [forever|retail] < /dev/null
-- 2026-12-16 review (Tools/secret-guard-review.md, "Frames.lua:18101"): `area = (width or 0) *
-- (height or 0)` runs BEFORE the `issecretvalue(area)` test, so a secret size errors first. One user
-- click per use (a typed /cine add or add mode). Whether another addon's frame can give a secret
-- GetSize: NOT KNOWN (rule forever.cdm.buff-icon-width-secret-in-fight: a frame anchored to a
-- Cooldown Manager icon's size reads secret in a fight).
-- The stand-in secret (Tools/offline/secretstandin.lua) raises on arithmetic, index, join, compares.
-- LIMIT: plain Lua 5.1 cannot make == / ~= on a secret raise (no == is involved here).
--   FAIL = the failure we are after (old code). The once-only skip log is counted over the whole run.
local client = arg and arg[1] or "forever"
local Secret = dofile("Tools/offline/secretstandin.lua")
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	Secret.Install()
end)
GetMouseFoci = function() return {} end -- (nothing under the mouse: the fallback picker runs)
GetMouseFocus = nil
UIPanelWindows, UISpecialFrames = {}, {} -- (the stand-in's stubs say yes to "is a window")
-- luacheck: pop
local db = ns.db

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- (Every 'safety' line of the whole run: a skip is logged once a session, and the cases before the last one
-- already used it, so the once-only check counts them all.)
local safetyLines = {}
do
	local realLog = ns.Log
	ns.Log = function(category, text)
		if category == "safety" then safetyLines[#safetyLines + 1] = tostring(text) end
		return realLog(category, text)
	end
end

-- Candidates: UIParent's children, each named, shown and under the mouse; size is what each gives.
local children = {}
local function Make(name, width, height)
	local frame = CreateFrame("Frame", name, UIParent)
	rawset(frame, "GetSize", function() return width, height end)
	rawset(frame, "IsVisible", function() return true end)
	rawset(frame, "IsMouseOver", function() return true end)
	rawset(frame, "GetFrameStrata", function() return "MEDIUM" end)
	return frame
end
-- luacheck: push ignore 111 112 113 121 122
rawset(UIParent, "GetChildren", function() return unpack(children) end)
-- luacheck: pop
local touches
local function Pick(list)
	children = list
	db.extraFrames = {}
	db.ignoredFrames = db.ignoredFrames or {}
	Secret.Reset()
	local printed = {}
	local realPrint = ns.Print
	ns.Print = function(text) printed[#printed + 1] = tostring(text) end
	local ok, err = xpcall(function() return ns.AddUnderMouse() end, debug.traceback)
	ns.Print = realPrint
	touches = Secret.touches
	local picked
	for name in pairs(db.extraFrames) do picked = name end
	local at = not ok and tostring(err):match("Frames%.lua:(%d+)") or nil
	return ok, err, at, picked, printed
end

local big = Make("CinePickBig", 300, 300)
local small = Make("CinePickSmall", 50, 50)
local mid = Make("CinePickMid", 120, 80)
-- (A fresh small frame for each later pick: one picked is faded and "seen", so a second pick of it says "already".)
local small2 = Make("CinePickSmall2", 50, 50)

-- 1. Plain candidates: the smallest wins (as before any fix).
local ok, err, _, picked, printed1 = Pick({ big, mid, small })
Check("1 plain sizes: no error", ok, not ok and tostring(err):match("^[^\n]*") or nil)
Check("1 plain sizes: the smallest frame is picked", picked == "CinePickSmall", tostring(picked) .. "; said: " .. table.concat(printed1, " / "))

-- 2. The case under test: a candidate with a secret size first, then plain ones.
local secretFrame = Make("CinePickSecret", Secret.New("number"), Secret.New("number"))
local at
ok, err, at, picked = Pick({ secretFrame, big, small2 })
Check("2 a secret-size frame in the list: no error", ok,
	not ok and ("Frames.lua:" .. tostring(at) .. ": " .. tostring(err):match("^[^\n]*")) or nil)
Check("2 a secret-size frame in the list: nothing used a secret", touches == 0, touches .. " uses")
Check("2 a secret-size frame in the list: the smallest plain frame is still picked", picked == "CinePickSmall2", picked)

-- 3. Only a secret-size frame: nothing picked, no error (the hover message instead).
ok, err, _, picked = Pick({ secretFrame })
Check("3 only a secret-size frame: no error", ok, not ok and tostring(err):match("^[^\n]*") or nil)
Check("3 only a secret-size frame: nothing is picked", picked == nil, picked)

-- 4. The skip's log, once (waits for the fix: no skip line exists yet, so it cannot pass now).
do
	Check("4 a secret size logs one 'safety' skip line over the whole run (once-only)", #safetyLines == 1, #safetyLines .. " lines")
end

-- 5. A frame that can't be measured ("Can't measure restricted regions", what hangs on a nameplate): skipped, the
-- smallest of the others picked, its name logged (B357).
do
	local refuses = Make("CinePickRefuses", 10, 10)
	rawset(refuses, "IsMouseOver", function() error("Can't measure restricted regions") end)
	local small3 = Make("CinePickSmall3", 50, 50)
	local before = #safetyLines
	ok, err, _, picked = Pick({ refuses, big, small3 })
	Check("5 a frame that refuses: no error", ok, not ok and tostring(err):match("^[^\n]*") or nil)
	Check("5 a frame that refuses: the smallest other frame is picked", picked == "CinePickSmall3", picked)
	Check("5 a frame that refuses: its name is logged", #safetyLines == before + 1
		and safetyLines[#safetyLines]:find("CinePickRefuses", 1, true) ~= nil, safetyLines[#safetyLines])
	ok, err, _, picked = Pick({ refuses })
	Check("5 only a frame that refuses: nothing picked, no error", ok and picked == nil, not ok and tostring(err):match("^[^\n]*") or picked)
end

print(fails == 0 and ("all passed") or (fails .. " failed"))
if fails > 0 then os.exit(1) end

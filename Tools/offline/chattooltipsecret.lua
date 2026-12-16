-- The tooltip hook that takes the green "<...>" hint line off a chat tab's and a nameplate's tooltip
-- (UI/Chat.lua, DropTabHint, run after GameTooltip:Show) with a line's text secret (offline, Lua 5.1
-- via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/chattooltipsecret.lua [forever|retail] < /dev/null
-- 2026-12-16 review (Tools/secret-guard-review.md, U-T1): the copy loop checks the text with
-- type(text) ~= "string" only (a secret keeps its type), stores it, and the loop that trims blank
-- lines at the end does keep[#keep][1]:find("%S") on it. Rule forever.tooltip.lines-secret-in-instance
-- (a mob tooltip's lines are secret in an instance); whether a friendly plate's or a tab's are is NOT
-- KNOWN. CORRECTION to the review: the hook runs DropTabHint inside pcall, so the error does NOT reach
-- the game's handler or the 5-in-3-s stop: it is swallowed and noted in /cine debug tiphint
-- ("error: ..."), the hint line simply stays. A silent failure, not a stop. So this test counts the
-- stand-in's uses (Secret.touches, which a pcall cannot hide) and reads the tiphint note.
-- The stand-in secret (Tools/offline/secretstandin.lua) raises on index, join, arithmetic, compares,
-- tostring. LIMIT: plain Lua 5.1 cannot make == / ~= on a secret raise (no == is involved here).
--   FAIL = the failure we are after (old code). The once-only skip log is counted over the whole run.
local client = arg and arg[1] or "forever"
local Secret = dofile("Tools/offline/secretstandin.lua")
local showHook
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	Secret.Install()
	local plainHooks = hooksecurefunc
	hooksecurefunc = function(target, name, fn)
		if type(target) == "table" and rawget(target, "_name") == "GameTooltip" and name == "Show" and not showHook then
			showHook = fn -- (the first one on GameTooltip:Show is UI/Chat.lua's: checked below)
			return
		end
		return plainHooks(target, name, fn)
	end
	InCombatLockdown = function() return false end
end)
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

-- Which hook is it? The first hooksecurefunc(GameTooltip, "Show") any file made.
Check("0: a hook on GameTooltip:Show was made", type(showHook) == "function")
if not showHook then os.exit(1) end
local hookFile = debug.getinfo(showHook, "S").source
Check("0: it is UI/Chat.lua's", hookFile:find("UI[/\\]Chat%.lua") ~= nil, hookFile)
if not hookFile:find("UI[/\\]Chat%.lua") then os.exit(1) end

-- The tooltip as the game keeps it: lines of { text, r, g, b }; GameTooltipTextLeftN read through GetText.
local tip = GameTooltip
local lines = {}
local GREEN = { 0.1, 1, 0.1 }
local function Line(i)
	local fs = rawget(_G, "GameTooltipTextLeft" .. i)
	if not fs then
		fs = {}
		_G["GameTooltipTextLeft" .. i] = fs
	end
	fs.GetText = function() return lines[i] and lines[i][1] end
	fs.GetTextColor = function()
		local c = lines[i] and lines[i][2] or { 1, 1, 1 }
		return c[1], c[2], c[3], 1
	end
	return fs
end
for i = 1, 6 do Line(i) end
-- luacheck: push ignore 111 112 113 121 122
rawset(tip, "NumLines", function() return #lines end)
rawset(tip, "SetText", function(_, text, r, g, b)
	for i = #lines, 1, -1 do lines[i] = nil end
	lines[1] = { text, { r or 1, g or 1, b or 1 } }
end)
rawset(tip, "AddLine", function(_, text, r, g, b) lines[#lines + 1] = { text, { r or 1, g or 1, b or 1 } } end)
rawset(tip, "Show", function(self) return showHook(self) end)
-- luacheck: pop

-- The owners: a plate (its name NamePlateN: the open kind, reachable) and a chat tab (ChatFrameNTab).
local plate = CreateFrame("Frame", "NamePlate1")
local tab = CreateFrame("Frame", "ChatFrame1Tab")
db.plateHideTipHint = true
db.chatHideTabHint = true
db.handleFrames, db.handleChat = true, true -- (the tab's rule needs the Chat page on, and its master)
ns.BumpSettings()

local function Setup(owner, list)
	for i = #lines, 1, -1 do lines[i] = nil end
	for i, each in ipairs(list) do lines[i] = each end
	tip:SetOwner(owner, "ANCHOR_CURSOR")
end
local function Texts()
	local out = {}
	for i, each in ipairs(lines) do out[i] = Secret.Is(each[1]) and "<secret>" or tostring(each[1]) end
	return table.concat(out, "|")
end
local function TipNote()
	local note
	local realPrint = ns.Print
	ns.Print = function(text) if tostring(text):find("^tiphint: owner") then note = tostring(text) end end
	ns.TipHintDebug()
	ns.Print = realPrint
	return note
end
local function Show()
	Secret.Reset()
	return pcall(tip.Show, tip) -- (the hook pcalls DropTabHint itself)
end

local OWNERS = { { "plate", plate }, { "chat tab", tab } }
for _, owner in ipairs(OWNERS) do
	local who = owner[1]
	-- 1. Plain, hint and a trailing blank spacer: the hint goes, the blank goes, as before any fix.
	Setup(owner[2], { { "Name", { 1, 1, 1 } }, { "<Right click for Tab Settings>", GREEN }, { "", { 1, 1, 1 } } })
	local ok = Show()
	Check("1 " .. who .. ", plain hint + blank spacer: no error", ok)
	Check("1 " .. who .. ", plain hint + blank spacer: only the name is left", Texts() == "Name", Texts())
	Check("1 " .. who .. ", plain: the note says dropped", (TipNote() or ""):find("dropped", 1, true) ~= nil, TipNote())
	-- 2. Plain, no hint: left alone (nothing rebuilt).
	Setup(owner[2], { { "Name", { 1, 1, 1 } }, { "Level 5", { 1, 1, 1 } } })
	ok = Show()
	Check("2 " .. who .. ", plain, no hint: no error", ok)
	Check("2 " .. who .. ", plain, no hint: lines left as they were", Texts() == "Name|Level 5", Texts())
	-- 3. Secret line after the hint: the hint line may go or stay, but nothing may use the secret.
	local secret = Secret.New("string")
	Setup(owner[2], { { "Name", { 1, 1, 1 } }, { "<Right click for Tab Settings>", GREEN }, { secret, { 1, 1, 1 } } })
	Show()
	local touches = Secret.touches
	Check("3 " .. who .. ", secret line 3 after a hint: nothing used the secret", touches == 0, touches .. " uses")
	local note = TipNote()
	Check("3 " .. who .. ", secret line 3 after a hint: the tiphint note has no error",
		note ~= nil and not note:find("error", 1, true), note)
	Check("3 " .. who .. ", secret line 3 after a hint: the secret line is still on the tooltip",
		Texts():find("<secret>", 1, true) ~= nil, Texts())
	-- 4. Secret line 2, no hint at all (a mob-like tooltip over the plate, or a tab with a secret line).
	local secret2 = Secret.New("string")
	Setup(owner[2], { { "Name", { 1, 1, 1 } }, { secret2, { 1, 1, 1 } } })
	Show()
	Check("4 " .. who .. ", secret line 2, no hint: nothing used the secret", Secret.touches == 0, Secret.touches .. " uses")
	Check("4 " .. who .. ", secret line 2, no hint: lines left as they were", Texts() == "Name|<secret>", Texts())
	Check("4 " .. who .. ", secret line 2, no hint: issecretvalue asked about it", (Secret.asked[secret2] or 0) > 0)
end

-- 5. The skip's log, once (waits for the fix: no skip line exists yet, so it cannot pass now).
do
	Check("5 a secret line logs one 'safety' skip line over the whole run (once-only)", #safetyLines == 1, #safetyLines .. " lines")
end

print(fails == 0 and ("all passed") or (fails .. " failed"))
if fails > 0 then os.exit(1) end

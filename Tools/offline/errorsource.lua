-- Whose error or warning the dev error window says it is (offline, Lua 5.1
-- via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/errorsource.lua < /dev/null
-- A warning from ShortestPathForever's error handler came with its path cut
-- short ("...ortestPathForever/...") and showed as "?, tainted by
-- ShortestPathForever" (Forever 2026-11-21). Now another addon's taint with
-- no folder found names that addon; our own lines read as before.
-- And which log lines open that window (the secret-value notes don't).
-- Says PASS or FAIL per check.
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")

local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(got) .. ")")
end

local Source = ns.DevErrorSource
Check("test hook there", type(Source), "function")
if type(Source) ~= "function" then os.exit(1) end

Check("foreign, path cut short",
	Source("...ortestPathForever/Libs/ForeverCore/Core/SafeCall.lua:300: attempt to index local 'text' "
		.. "(a secret string value, while execution tainted by 'ShortestPathForever')"),
	"ShortestPathForever, another addon's")
Check("ours, path cut short, our taint",
	Source("...nematicDev/Style/UnitStyle.lua:12: boom (a secret number value, while execution tainted by 'CinematicDev')"),
	"?, tainted by CinematicDev")
Check("ours, full path",
	Source("Interface/AddOns/CinematicDev/Style/UnitStyle.lua:12: boom"),
	"CinematicDev")
Check("game file tainted by us",
	Source("Interface/AddOns/Blizzard_UnitFrame/UnitFrame.lua:250: compare (while execution tainted by 'CinematicDev')"),
	"Blizzard_UnitFrame, tainted by CinematicDev")
Check("folder in the stack wins over taint",
	Source("...cut/Foo.lua:1: x (tainted by 'Other')", "[Interface/AddOns/Other/Foo.lua]:1: in main chunk"),
	"Other")
Check("nothing to go on", Source("something broke"), "?")

-- The designed once-a-session notes (a secret value skipped) stay in the log but never open the error box
-- (the user, 2027-01-02: one came every session and read as an error). Any other 'safety' line, a warning
-- and a caught error still show there.
do
	local function InBox(text)
		for _, entry in ipairs(ns.DevErrorEntries()) do
			if entry.message:find(text, 1, true) then return true end
		end
		return false
	end
	local logged = {}
	local realLog = ns.Log
	ns.Log = function(category, text, ...)
		logged[#logged + 1] = category .. ": " .. tostring(text)
		return realLog(category, text, ...)
	end
	local function Lines(text)
		local n = 0
		for _, line in ipairs(logged) do
			if line:find(text, 1, true) then n = n + 1 end
		end
		return n
	end
	ns.NoteSecretSkip("Box test place")
	ns.NoteSecretSkip("Box test place")
	Check("secret skip: in the log once, no deverror copy", Lines("Box test place"), 1)
	Check("secret skip: not in the box", InBox("Box test place"), false)
	ns.Log("safety", "box test: an update loop kept failing")
	Check("another safety line: in the box", InBox("box test: an update loop"), true)
	ns.Log("warning", "box test: a warning")
	Check("a warning: in the box", InBox("box test: a warning"), true)
	ns.DevTap("caught", "box test: a caught error", "stack")
	Check("a caught error: in the box", InBox("box test: a caught error"), true)
	ns.Log = realLog
end

-- Every "a secret ... was skipped / left" note in the code is marked quiet (the ones not through NoteSecretSkip too).
for _, file in ipairs({ "Diagnostics.lua", "Frames.lua", "UI/Chat.lua" }) do
	local notes, loud = 0, 0
	for line in io.lines(file) do
		if line:find('ns.Log("safety"', 1, true) and line:find("a session)", 1, true) then
			notes = notes + 1
			if not line:find('", true)', 1, true) then loud = loud + 1 end
		end
	end
	Check(file .. ": its secret note found", notes, 1)
	Check(file .. ": its secret note is quiet", loud, 0)
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end

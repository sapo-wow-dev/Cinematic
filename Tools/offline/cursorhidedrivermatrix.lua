-- Cursor Hide's driver (its every-frame OnUpdate) runs only when it has work
-- (2026-12-03, asked: "why would we ever check when the show in row is not
-- true?"): Replace cursor icon on (it works everywhere), or in CineMode with
-- the Show in row on; the Hide Cursor key's own run till the cursor's back.
-- Before, it ran every frame whenever the page was on and read the row 4
-- times a second to see it come on. Core.lua's ns.WatchRow starts and stops
-- it from the tick's second half.
--   python -I Tools/offline/run.py Tools/offline/cursorhidedrivermatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cursorhidedrivermatrix.lua forever --base <ref>
-- path=apply: the state set, then the page's own apply (ns.ApplyCursorHide).
-- path=watch: the driver left as the opposite state had it, then only the
-- tick's watcher asked (ns.CheckRowWatchers): it must follow by itself.
-- path=switch: the page switch's apply as the page calls it, with the
-- switch's value (true), which must not start it where it has no work.
-- path=key: the Hide Cursor key pressed first: its run stays whatever the
-- row says, till the key again.
-- After the matrix: the watcher reads no row out of CineMode or with the
-- page off (no rule worked out there), and a row flip is seen on the next ask.
local client = arg and arg[1] or "forever"
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetCursorInfo = function() return nil end
	GetCursorPosition = function() return 100, 100 end
	SetCursor = function() return true end
	ResetCursor = function() end
	IsMouselooking = function() return false end
	IsMouseButtonDown = function() return false end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db

-- The driver: the frame CursorHide.lua last gave an OnUpdate (old code too).
local running = {}
local SetOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, ...)
	local info = fn and debug.getinfo(fn, "S")
	if fn == nil or (info and info.source:find("CursorHide", 1, true)) then
		if fn ~= nil or running[frame] ~= nil then running[frame] = fn ~= nil end
	end
	return SetOnUpdate(frame, fn, ...)
end
local function DriverOn()
	for _, on in pairs(running) do
		if on then return true end
	end
	return false
end

local rowOn, reads = false, 0
ns.RowOnNow = function()
	reads = reads + 1
	return rowOn
end
-- (fresh: as after ns.FramesWatch or a whole frames pass; not: as the
-- tick's second half asks, which reads no row.)
local function Watch(notFresh)
	if ns.CheckRowWatchers then ns.CheckRowWatchers(not notFresh) end
end
local function SetState(c)
	CinematicDB.cursorHideAccepted = true
	db.mouseover = true -- (the Mouse hub's switch, over the page's: off by default)
	db.cursorHide = c.page == "on"
	db.cursorHideAlways = false
	db.cursorReplaceIcon = c.replace == "on"
	ns.lastCinematic = c.cine == "on"
	rowOn = c.row == "on"
end

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "cursorhide-driver",
	fixed = { client = client },
	dims = {
		{ "page", { "on", "off" } },
		{ "replace", { "on", "off" } },
		{ "cine", { "on", "off" } },
		{ "row", { "on", "off" } },
		{ "path", { "apply", "watch", "switch", "key" } },
	},
	cell = function(c)
		if c.path == "watch" then
			-- (the opposite first: the driver as it had it, the watcher told so)
			SetState({ page = "on", replace = c.replace == "on" and "off" or "on", cine = c.cine == "on" and "off" or "on",
				row = c.row == "on" and "off" or "on" })
			ns.ApplyCursorHide()
			Watch()
			SetState(c)
			Watch()
		elseif c.path == "switch" then
			SetState(c)
			ns.ApplyCursorHide()
			Watch()
			-- (PageSwitch's onChange(value): as the page passes it)
			ns.ApplyCursorHide(true)
		elseif c.path == "key" then
			SetState(c)
			ns.ApplyCursorHide()
			Watch()
			_G.Cinematic_HideCursor()
			Watch()
		else
			SetState(c)
			ns.ApplyCursorHide()
			Watch()
		end
		local out = "driver=" .. (DriverOn() and "on" or "off")
		if c.path == "key" then
			_G.Cinematic_HideCursor() -- (pressed again: its run over, Apply again)
			out = out .. " after-key=" .. (DriverOn() and "on" or "off")
		end
		-- (Back to off for the next cell.)
		SetState({ page = "off", replace = "off", cine = "off", row = "off" })
		ns.ApplyCursorHide()
		Watch()
		return out
	end,
	pins = {
		-- (Work: page on, and Replace on or CineMode with the row on.)
		{ "", "driver=off" },
		{ "page=on replace=on", "driver=on" },
		{ "page=on cine=on row=on", "driver=on" },
		-- (The key: its run whatever the row says, but not with the page off
		-- unless accepted: accepted here, so on; after, as the rest.)
		{ "path=key", "driver=on after-key=off" },
		{ "path=key page=on replace=on", "driver=on after-key=on" },
		{ "path=key page=on cine=on row=on", "driver=on after-key=on" },
	},
})
local fails = cells.fails or 0

-- The watcher's reads: none where no row can matter; a flip seen at once.
local function Check(label, ok)
	print(("%s cursorhide-driver | %s"):format(ok and "PASS" or "FAIL", label))
	if not ok then fails = fails + 1 end
end
if ns.CheckRowWatchers then
	for _, case in ipairs({
		{ "page off: no row read", { page = "off", replace = "off", cine = "on", row = "on" } },
		{ "CineMode off: no row read", { page = "on", replace = "off", cine = "off", row = "on" } },
		{ "Replace on: no row read", { page = "on", replace = "on", cine = "on", row = "off" } },
	}) do
		SetState(case[2])
		Watch()
		reads = 0
		Watch()
		Watch()
		Check(case[1], reads == 0)
	end
	SetState({ page = "on", replace = "off", cine = "on", row = "off" })
	ns.ApplyCursorHide()
	Watch()
	Check("row off in CineMode: stopped", not DriverOn())
	rowOn = true
	Watch()
	Check("row comes on: started on the next ask", DriverOn())
	rowOn = false
	Watch()
	Check("row goes off: stopped on the next ask", not DriverOn())
	db.cursorHideAlways = true
	Watch()
	Check("Always ticked, row off: started", DriverOn())
	db.cursorHideAlways = false
	ns.lastCinematic = false
	Watch(true)
	Check("CineMode off (second half's ask): stopped, no row read", not DriverOn())
	-- (The second half reads no row: it keeps the last answer, and a new
	-- CineMode starts off till a fresh read.)
	rowOn = true
	ns.lastCinematic = true
	reads = 0
	Watch(true)
	Check("CineMode on, second half's ask: no row read, not started yet", reads == 0 and not DriverOn())
	Watch()
	Check("then the frames pass's ask: started", DriverOn())
	rowOn = false
	reads = 0
	Watch(true)
	Check("row goes off, second half's ask: no row read, still running", reads == 0 and DriverOn())
	Watch()
	Check("then the frames pass's ask: stopped", not DriverOn())
	-- (A setting changed: the page's apply reads afresh, and the watcher keeps it.)
	rowOn = true
	ns.ApplyCursorHide()
	Watch(true)
	Check("the page's apply reads the row; the second half's ask keeps it running", DriverOn())
	SetState({ page = "off", replace = "off", cine = "off", row = "off" })
	Watch()
else
	print("SKIP cursorhide-driver | no ns.CheckRowWatchers (old code)")
end
print(("cursorhide-driver: %d failed"):format(fails))
if fails > 0 then os.exit(1) end

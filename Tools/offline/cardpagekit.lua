-- /cine debug cardpage (Dev/CardVisionPageTest.lua) rehearsed in the Menu Lab's window through the real test kit, in
-- pretend time, the one drag done for the player; its settings back at the end.
--   python -I Tools/offline/many.py --clients cardpagekit
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client = arg and arg[1] or "forever"
-- (Its own file each run: two at once shared one, 2026-12-26.)
local out = ("Tools/style-lab/out/cardpagekit-%s-%s%d.json"):format(client, tostring({}):match("%x+$"), os.time() % 100000)
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text .. (not ok and more and " (" .. tostring(more) .. ")" or ""))
end
_G.MENU_DUMP_AFTER = function(ns, _, _, Flush)
	local db = ns.GetDB()
	local function Snap()
		local made = {}
		for key, value in pairs(db) do
			if type(key) == "string" and type(value) ~= "table" and (key:find("^card") or key:find("^tabOn:Card") or key == "styleGeneral") then made[key] = value end
		end
		return made
	end
	db.cardSize_zone, db.cardLookFont_danger = 50, "friz" -- (a player's own)
	local before = Snap()
	local now, timers = 1000, {}
	GetTime = function() return now end
	-- (Pretend time too: its cost step's limits are for the game. By the PC's clock a layout took 17 of its 25 ms alone and
	-- failed with other checks running beside it, 2026-12-26.)
	debugprofilestop = function() return now * 1000 end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
		timers[#timers + 1] = t
		return t
	end
	Screenshot = function() end
	StaticPopup_Visible, StaticPopup_Hide = function() end, function() end
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	ns.HandleSlash("debug cardpage")
	local log, done, dragged
	for _ = 1, 20000 do
		now = now + 0.05
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.off then table.remove(timers, i)
			elseif t.at <= now then
				if t.every then t.at = now + t.every else table.remove(timers, i) end
				t.fn(t)
			end
		end
		Flush(SettingsPanel, 0.05)
		log = CinematicDB.cardPageTestLog
		for _, line in ipairs(log or {}) do
			done = done or line:find("DONE: ", 1, true) and line
			if not dragged and line:find("drag the word to another", 1, true) then
				dragged = true
				ns.cardPages["Card Vision"].dropped = { to = "third", nowX = 80, nowY = 160 }
				ns.cardPages["Card Vision"].PutSpot("third")
			end
		end
		if done then break end
	end
	for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 230)) end
	Check(done and done:find(" 0 fail", 1, true), "the in-game test finishes, nothing failed", tostring(done))
	Check(dragged, "it asks for the one drag")
	local left, after = {}, Snap()
	for key, value in pairs(before) do if after[key] ~= value then left[#left + 1] = key .. ": " .. tostring(value) .. " > " .. tostring(after[key]) end end
	for key, value in pairs(after) do if before[key] == nil then left[#left + 1] = key .. ": nil > " .. tostring(value) end end
	Check(#left == 0, "it leaves your settings as they were", table.concat(left, " | "):sub(1, 500))
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=card vision")
os.remove(out)
print(("%d of %d failed"):format(fails, tried))
if fails > 0 then os.exit(1) end

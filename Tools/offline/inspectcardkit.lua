-- /cine debug inspectcard (Dev/WhyTest.lua) itself, in pretend time in the Menu Lab's window, before the game sees it:
--   python -I Tools/offline/run.py Tools/offline/inspectcardkit.lua [client]
-- luacheck: ignore 111 112 113 121 122 211 212 431
local client = arg and arg[1] or ...
client = client and client ~= "" and client or "forever"
local fails = 0
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	-- (A scroll moves what it holds, as in the game: the lab only notes it.)
	wow.Methods.SetVerticalScroll = function(self, value)
		self._scrollY = value
		local child = self:GetScrollChild()
		if child then child:SetPoint("TOPLEFT", self, "TOPLEFT", 0, value) end
	end
	local now, timers = 1000, {}
	GetTime = function() return now end
	debugprofilestop = function() return os.clock() * 1000 end
	GetCursorPosition = function() return 500, 500 end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
		timers[#timers + 1] = t
		return t
	end
	Screenshot = function() end
	StaticPopup_Visible, StaticPopup_Hide = function() end, function() end
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	ns.IsCineModeOn = function() return true end
	ns.lastCinematic = true
	-- (Stand-in frames of the rows it tries, hidden with nothing ticked.)
	local notes = {} -- (as the frames pass notes them, each tick)
	for _, key in ipairs({ "player", "minimap", "chat", "mainbar", "buffs", "quests" }) do
		local row
		for _, item in ipairs(ns.COMBAT_SHOW) do if item.key == key then row = item end end
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:SetSize(100, 40)
		frame:SetPoint("CENTER")
		local entry = { frame = frame, name = row.frames and row.frames[1] or "Kit_" .. key, group = row.groups and row.groups[1] or key }
		table.insert(ns.managed, 1, entry)
		ns.db.cineShow[key] = false
		notes[#notes + 1] = function()
			local up = ns.IsCineShowOn(key)
			ns.WhyNote(entry, up and 1 or 0, key, true, {}, {}, nil, up, nil, nil, nil, false, nil, false, nil, {}, nil, nil, nil, {}, nil, {})
		end
		notes[#notes]()
	end
	ns.EditModeActive = function() return false end
	ns.HandleSlash("debug inspectcard")
	local log, done
	for _ = 1, 6000 do
		now = now + 0.05
		for _, note in ipairs(notes) do note() end
		local _, card = ns.why.Picked()
		if card and card:IsShown() then card:GetScript("OnUpdate")(card, 0.05) end -- (it fills itself again as it does in the game)
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.off then table.remove(timers, i)
			elseif t.at <= now then
				if t.every then t.at = now + t.every else table.remove(timers, i) end
				t.fn(t)
			end
		end
		Flush(SettingsPanel, 0.05)
		log = CinematicDB.inspectCardTestLog
		for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
		if done then break end
	end
	for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 200)) end
	local whole = done and done:find(" 0 fail", 1, true) and not table.concat(log, "\n"):find("verdict SKIP", 1, true)
	if not whole then fails = fails + 1 print("FAIL " .. tostring(done)) end
	print((fails == 0 and "PASS" or "FAIL") .. " inspectcardkit " .. client)
end
local out = "Tools/style-lab/out/inspectcardkit-" .. client .. ".json"
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=bubble style")
os.remove(out)
if fails > 0 then os.exit(1) end

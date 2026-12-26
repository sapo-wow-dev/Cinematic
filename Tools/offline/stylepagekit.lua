-- /cine debug stylepage (Dev/StylePageTest.lua) itself, in pretend time in the Menu Lab's window, before the game sees it:
--   python -I Tools/offline/run.py Tools/offline/stylepagekit.lua [forever|retail] [custom] < /dev/null
--   (custom: a border of your own saved before it starts, as on the user's Forever: q4866)
-- luacheck: ignore 111 112 113 121 122 211 212 431
local client = arg and arg[1] or ...
client = client and client ~= "" and client or "forever"
local fails = 0
local custom = arg and arg[2] == "custom"
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local warned = #wow.warnings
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
	ns.IsCineModeOn = function() return false end
	if custom then ns.db.styleBorder = "custom" if ns.BumpSettings then ns.BumpSettings() end end
	local function Snap()
		local made = {}
		for key, value in pairs(ns.db) do if type(value) ~= "table" and ns.KnownProfileSetting(key, value) then made[key] = value end end
		return made
	end
	local was = Snap()
	ns.HandleSlash("debug stylepage")
	local log, done
	for _ = 1, 4000 do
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
		log = CinematicDB.stylePageTestLog or CinematicDB.stylePageTest
		for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
		if done then break end
	end
	for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 200)) end
	if not (done and done:find(" 0 fail", 1, true)) then fails = fails + 1 print("FAIL " .. tostring(done)) end
	for key, value in pairs(Snap()) do if was[key] ~= value then fails = fails + 1 print("FAIL not put back: " .. key, was[key], value) end end
	for key in pairs(was) do if ns.db[key] == nil then fails = fails + 1 print("FAIL lost: " .. key) end end
	for i = warned + 1, #wow.warnings do fails = fails + 1 print("FAIL warning: " .. wow.warnings[i]) end
	print((fails == 0 and "PASS" or "FAIL") .. " stylepagekit " .. client)
end
local out = "Tools/style-lab/out/stylepagekit-" .. client .. ".json"
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=style")
os.remove(out)
if fails > 0 then os.exit(1) end

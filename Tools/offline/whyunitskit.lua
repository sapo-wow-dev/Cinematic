-- /cine debug whyunits (Dev/WhyTest.lua) itself, in pretend time in the Menu Lab's window, before the game sees it,
-- a pretend player pointing at an NPC with a nameplate and clicking:
--   python -I Tools/offline/run.py Tools/offline/whyunitskit.lua [client]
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
	-- (The NPC under the mouse, its nameplate, and the click two seconds after Inspect comes up.)
	local plate = CreateFrame("Frame")
	plate.UnitFrame = CreateFrame("Frame")
	plate.UnitFrame.unit, plate.namePlateUnitToken = "nameplate1", "nameplate1"
	local npc = { mouseover = true, nameplate1 = true }
	UnitExists = function(unit) return npc[unit] or unit == "player" end
	UnitName = function(unit) return npc[unit] and "Brewmaster Drohn" or unit == "player" and "Player" or nil end
	UnitGUID = function(unit) return npc[unit] and "Creature-0-0-0-0-1" or unit == "player" and "Player-1-1" or nil end
	C_NamePlate = C_NamePlate or {}
	C_NamePlate.GetNamePlateForUnit = function(unit) return npc[unit] and plate or nil end
	C_NamePlate.GetNamePlates = function() return { plate } end
	ns.managed = {}
	local pointed = 0
	local function Player()
		if not ns.whyPicking or ns.why.Picked() then return end
		local overlay = select(4, ns.why.Picked())
		overlay:GetScript("OnUpdate")(overlay, 0.1)
		pointed = pointed + 1
		if pointed > 40 then overlay:GetScript("OnMouseUp")(overlay, "LeftButton") end
	end
	ns.HandleSlash("debug whyunits")
	local log, done
	for _ = 1, 6000 do
		now = now + 0.05
		Player()
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.off then table.remove(timers, i)
			elseif t.at <= now then
				if t.every then t.at = now + t.every else table.remove(timers, i) end
				t.fn(t)
			end
		end
		Flush(SettingsPanel, 0.05)
		log = CinematicDB.whyUnitsTestLog
		for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
		if done then break end
	end
	for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 200)) end
	if not (done and done:find(" 0 fail", 1, true)) then fails = fails + 1 print("FAIL " .. tostring(done)) end
	print((fails == 0 and "PASS" or "FAIL") .. " whyunitskit " .. client)
end
local out = "Tools/style-lab/out/whyunitskit-" .. client .. ".json"
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=bubble style")
os.remove(out)
if fails > 0 then os.exit(1) end

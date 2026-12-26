-- The two music demos (the Audio row's eye, and the welcome shelf's music) while CineMode's own music would play: the demo's
-- fade is the demo's, your music setting and volume are yours again after, and the volume kept as yours is still the one it
-- was. The audit kit's matrix, 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/musicdemomatrix.lua [forever|retail] < /dev/null
-- Each cell: after the demo, stopped or run to its end: the game's music, its volume and the kept one; walking with Pause
-- when moving on, CineMode's music looks after your volume meanwhile.
-- luacheck: ignore 111 112 113 121 122 143 212
local client = arg and arg[1] or "forever"
local now, tickers, loops = 100, {}, {}
local cvars = { Sound_EnableMusic = "0", Sound_MusicVolume = "0.4", Sound_EnableAllSound = "1" }
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	C_Timer.NewTicker = function(every, fn)
		local t = { next = now + every, every = every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	local get, set = GetCVar, SetCVar
	GetCVar = function(name) return cvars[name] or get(name) end
	SetCVar = function(name, value, ...)
		if not cvars[name] then return set(name, value, ...) end
		cvars[name] = tostring(value)
		return true
	end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
end)
local db = ns.db
local SetOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, clear) loops[frame] = fn return SetOnUpdate(frame, fn, clear) end
local function Run(seconds, cine)
	for _ = 1, seconds * 20 do
		now = now + 0.05
		local due = {}
		for _, fn in pairs(loops) do due[#due + 1] = fn end
		for _, fn in ipairs(due) do pcall(fn, nil, 0.05) end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every pcall(t.fn, t) end
		end
		ns.UpdateMusic(cine, 0.05)
	end
end
local window = CreateFrame("Frame")
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "music-demo-" .. client,
	fixed = { client = client },
	dims = { { "demo", { "atmoAudio", "audio" } }, { "music", { "off", "on" } }, { "page", { "on", "off" } },
		{ "cine", { "stays off", "comes on" } }, { "ends", { "stopped", "itself" } },
		{ "walking", { "no", "yes" } } },
	cell = function(c)
		ns.StopShowMe()
		db.enabled, db.musicInCinematic, db.visualEffects = true, c.page == "on", true
		db.outsideCineMusic, db.musicAlways = true, true
		-- (Walking with Pause when moving on: that pause fades your own music.)
		db.musicPauseWhenMoving, ns.playerMoving = c.walking == "yes", false
		db.savedCVars.Sound_EnableMusic, db.savedCVars.Sound_MusicVolume = nil, nil
		cvars.Sound_EnableMusic, cvars.Sound_MusicVolume = c.music == "on" and "1" or "0", "0.4"
		db.musicVolume, db.musicFatigue = 0.4, 0
		ns.BumpSettings()
		Run(2, false)
		cvars.Sound_EnableMusic, cvars.Sound_MusicVolume, db.musicVolume = c.music == "on" and "1" or "0", "0.4", 0.4
		if not ns.ShowMe(c.demo, window, true) then return "didn't start" end
		ns.playerMoving = c.walking == "yes"
		Run(3, c.cine == "comes on")
		if c.ends == "stopped" then ns.StopShowMe() else Run(30, c.cine == "comes on") end
		-- (Pause when moving holds your music till the next camera: turned off, what's left is the demo's doing.)
		ns.playerMoving, db.musicPauseWhenMoving = false, false
		ns.BumpSettings()
		Run(20, false) -- (CineMode's own, if it started after, out again)
		return ("music=%s volume=%.2f kept=%.2f"):format(cvars.Sound_EnableMusic, tonumber(cvars.Sound_MusicVolume),
			tonumber(db.musicVolume) or -1)
	end,
	expect = function(c) return ("music=%s volume=0.40 kept=0.40"):format(c.music == "on" and "1" or "0") end,
})

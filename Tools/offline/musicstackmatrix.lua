-- Who switched the game's music, when the call stack can't be read (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-29-secret-stack-unknown.md):
--   python -I Tools/offline/run.py Tools/offline/musicstackmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/musicstackmatrix.lua --base <ref>
-- The music held by Cinematic (a saved setting to give back), then a write
-- of Sound_EnableMusic or Sound_MusicVolume from Cinematic, from someone
-- else (you, or another addon), or with a secret call stack (the game
-- won't say: a hook on its secret work). Each cell: the music setting
-- Cinematic will give back at logout, and the volume it knows as its own.
-- The rule (release review 2026-11-29): a write Cinematic can't place is
-- not taken as yours, and what it knew about its own volume stays.

local client = arg and arg[1] or "forever"
local SECRET = "<a secret call stack>"
local stackNow = ""
local hooks = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	debugstack = function() return stackNow end
	issecretvalue = function(v) return v == SECRET end
	-- (The stand-in's hooks do nothing: Music.lua's SetCVar ones kept here to call.)
	local Hook = hooksecurefunc
	hooksecurefunc = function(a, b, c)
		local fn = type(a) == "table" and c or b
		local info = type(fn) == "function" and debug and debug.getinfo and debug.getinfo(fn, "S")
		if info and tostring(info.source):find("Music.lua", 1, true)
			and (b == "SetCVar" or a == "SetCVar") then
			hooks[#hooks + 1] = fn
		end
		return Hook(a, b, c)
	end
	-- luacheck: pop
end)
local db = ns.db

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "music-stack",
	fixed = { client = client },
	dims = {
		{ "setting", { "enable", "volume" } },
		{ "writer", { "cinematic", "other", "secret" } },
	},
	cell = function(c)
		if #hooks == 0 then return "no SetCVar hooks from Music.lua" end
		db.savedCVars = db.savedCVars or {}
		db.savedCVars.Sound_EnableMusic = "1" -- (held: Cinematic gives this back)
		ns.musicKeep.own = 0.3
		stackNow = c.writer == "cinematic" and "[Interface/AddOns/CinematicDev/Atmosphere/Music.lua]:1: in function"
			or c.writer == "other" and "[Interface/AddOns/OtherAddon/Other.lua]:1: in function" or SECRET
		local name = c.setting == "enable" and "Sound_EnableMusic" or "Sound_MusicVolume"
		local value = c.setting == "enable" and "0" or "0.5"
		SetCVar(name, value)
		for _, hook in ipairs(hooks) do pcall(hook, name, value) end
		stackNow = ""
		local out = ("giveBack=%s own=%s"):format(tostring(db.savedCVars.Sound_EnableMusic), tostring(ns.musicKeep.own))
		db.savedCVars.Sound_EnableMusic = nil
		return out
	end,
	pins = {
		-- (Cinematic's own writes: nothing taken as yours.)
		{ "setting=enable writer=cinematic", "giveBack=1 own=0.3" },
		{ "setting=volume writer=cinematic", "giveBack=1 own=0.5" },
		-- (Yours, or another addon's: your music setting is what comes back.)
		{ "setting=enable writer=other", "giveBack=0 own=0.3" },
		{ "setting=volume writer=other", "giveBack=1 own=nil" },
		-- (The game won't say: not taken as yours, what was known stays.)
		{ "writer=secret", "giveBack=1 own=0.3" },
	},
})

-- Loads the addon in one language and writes every L[...] lookup that found
-- no translation (any time: file load, ADDON_LOADED's TranslateFields, login,
-- every settings page built). Run by Tools/offline/locale_english.py, one
-- language per process:
--   python -I Tools/offline/run.py Tools/offline/locale_english.lua <locale> <out file> [client]
local locale, out, client = arg[1], arg[2], arg[3] or "forever"
local seen = {}
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow, ns)
	GetLocale = function() return locale end
	InCombatLockdown = function() return false end
	-- (Locales.lua makes ns.L once: its lookups that miss are logged.)
	setmetatable(ns, { __newindex = function(t, k, v)
		if k == "L" and type(v) == "table" then
			setmetatable(v, { __index = function(_, key)
				if type(key) == "string" then seen[key] = true end
				return key
			end })
		end
		rawset(t, k, v)
	end })
	local _ = wow
end)
-- luacheck: pop
if ns.MakeLazyPages then pcall(ns.MakeLazyPages, "locale_english") end
local f = assert(io.open(out, "wb"))
for key in pairs(seen) do
	f:write((key:gsub("\\", "\\\\"):gsub("\n", "\\n")), "\n")
end
f:close()

-- Tooltips' "After hovering for" before Parts has ever been opened (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/tooltipwaitreset.lua [forever|retail] < /dev/null
-- Reset page puts it back, and a search or /cine find opens Parts to show it (both were lost with e9dfdba5, 2026-12-30).
local K = dofile("Tools/offline/checkkit.lua")
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() end)
for _, e in ipairs(ns.lazySettingsPages) do if e.name == "Tooltips" then e.Make("x") end end
local P, db = ns.showPages.Tooltips, ns.GetDB()
local Reset = StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept
local start = ns.DEFAULTS.tooltipFullAfter
for _, value in ipairs({ 7, 0 }) do
	db.tooltipFullAfter = value
	Reset(nil, P.content)
	K.Is("Reset page, Parts never opened, from " .. value, db.tooltipFullAfter, start)
end
for id, view in pairs({ tooltipFullAfter = "parts", tooltipNoWaitQuest = "quests" }) do
	P.page.Go(nil)
	ns.OpenSettingByKey(id)
	K.Is("/cine find " .. id .. " opens its view", P.page.view, view)
end
db.tooltipFullAfter = 7
Reset(nil, P.content)
K.Is("Reset page, Parts opened", db.tooltipFullAfter, start)
K.Done()

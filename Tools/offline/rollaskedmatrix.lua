-- Roll Vision opened by yourself: Try it, Move, /cine rolls and /cine rolls test (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-29-roll-asked-outside-cine.md, B200):
--   python -I Tools/offline/run.py Tools/offline/rollaskedmatrix.lua [forever|retail] < /dev/null
-- switch: the page's; tick: Always or CineMode only; cine: CineMode on or not; next: nothing more, a setting of the page
-- changed, or CineMode going off. Each cell: the window up or not, and whether chat said to turn it on first.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local K = dofile("Tools/offline/rollkit.lua")(client)
if not K then print("PASS no Roll Vision on this client") return end
local ns, db = K.ns, K.db
-- luacheck: pop
local said
ns.Print = function(text) if tostring(text):find("loot roll window first", 1, true) then said = true end end
local OPEN = {
	try = function() ns.RollTry() end,
	move = function() ns.RollMove() end,
	rolls = function() ns.HandleSlash("rolls") end,
	test = function() ns.HandleSlash("rolls test") end,
	-- (By itself: a drop as it comes, not asked for.)
	drop = function() K.Send("LOOT_HISTORY_UPDATE_DROP", 1, 7) end,
}
local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "roll-asked",
	fixed = { client = client },
	dims = {
		{ "how", { "try", "move", "rolls", "test", "drop" } },
		{ "switch", { "on", "off" } },
		{ "tick", { "cinemode", "always" } },
		{ "cine", { "on", "off" } },
		{ "next", { "nothing", "setting", "cineoff" } },
	},
	cell = function(c)
		ns.CloseRollWindow()
		K.Fresh(false)
		db.rollWindow, db.outsideCineRoll = c.switch == "on", c.tick == "always"
		ns.lastCinematic = c.cine == "on"
		ns.BumpSettings()
		ns.RefreshRollWindow()
		K.Drop(7, K.Link(7))
		said = false
		OPEN[c.how]()
		if c.next == "setting" then ns.RefreshRollWindow() ns.RefreshRollStyle() end
		if c.next == "cineoff" then ns.lastCinematic = false ns.BumpSettings() ns.RefreshOutsideCine() end
		local window = _G.CinematicRolls
		return (window and window:IsShown() and "up" or "down") .. (said and ", turn it on first" or "")
	end,
	pins = {
		{ "", "up" },
		{ "how=drop tick=cinemode cine=off", "down" },
		{ "how=drop tick=cinemode next=cineoff", "down" },
		{ "switch=off", "down, turn it on first" },
		{ "switch=off how=drop", "down" },
	},
})
os.exit((cells.fails or 0) == 0 and 0 or 1)

-- Controller Forever's talk box and camera views against Quest talk and the
-- Shoulder Cam: a row each on Addons > Conflicts, Theirs to start with (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-cf-conflict-rows.md):
--   python -I Tools/offline/run.py Tools/offline/cfrowsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cfrowsmatrix.lua forever --base <ref>
-- Each cell: its version on or off (its talk box style, its camera view),
-- the row's pick (none yet, Theirs, Ours), ours on or off (Quest talk's tick,
-- the Shoulder Cam's). Says whose plays (yield: the addon ours stands aside
-- for), whether the row is listed, whether the login window asks about it,
-- and (Quest talk) whether its talk box is held hidden.
-- Right: no pick and Theirs as before (ours stands aside while its version
-- is on, never asked at login); Ours: ours plays, its talk box hidden while
-- Quest talk is on.

local client = arg and arg[1] or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")

ns.Print = function() end
ns.MarkChatHolders = function() end
-- (Their pages' switches on, up the tree: ours on or off is the tick alone.)
for _, start in ipairs({ "questTalk", "shoulderCam" }) do
	local switch = ns.PageSwitchOf(start)
	while switch do
		ns.db[switch] = true
		switch = ns.PageSwitchOf(switch)
	end
end

-- The stand-in Controller Forever: its talk box style and camera view.
local style, view = "cinematic", "game"
rawset(_G, "ControllerForever", {
	TalkBox = { style = function() return style end },
	Camera = { view = function() return view end },
})
rawset(_G, "ControllerForeverDB", {})
local box = CreateFrame("Frame", "ControllerForeverTalkBox", UIParent)
rawset(box, "_a", 1)
rawset(box, "SetAlpha", function(self, alpha) rawset(self, "_a", alpha) end)
rawset(box, "GetAlpha", function(self) return rawget(self, "_a") end)
local IsLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "ControllerForever" or IsLoaded(name) end -- luacheck: ignore 122
wow.Fire("ADDON_LOADED", "ControllerForever")

local LABEL = "Controller Forever"
local function Row(key)
	for _, row in ipairs(ns.CONFLICTS or {}) do
		if row.addon == LABEL and row.key == key then return row end
	end
	return nil
end

Matrix.Run({
	name = "cf-conflict-rows",
	fixed = { client = client },
	dims = {
		{ "feature", { "questTalk", "shoulderCam" } },
		{ "theirs", { "on", "off" } },
		{ "pick", { "none", "theirs", "ours" } },
		{ "ours", { "on", "off" } },
	},
	cell = function(c)
		style = (c.feature == "questTalk" and c.theirs == "on") and "cinematic" or "off"
		view = (c.feature == "shoulderCam" and c.theirs == "on") and "right" or "game"
		local db = ns.GetDB()
		db.conflictPicks = db.conflictPicks or {}
		db.conflictPicks[LABEL .. ":" .. c.feature] = c.pick ~= "none" and c.pick or nil
		ns.db.questVision = true
		ns.db.questTalkPadGame = false
		ns.db.questTalk = c.feature == "questTalk" and c.ours == "on"
		ns.db.shoulderCam = c.feature == "shoulderCam" and c.ours == "on"
		box:SetAlpha(1)
		if ns.UpdateConflictHolds then ns.UpdateConflictHolds() end
		local row = Row(c.feature)
		local asked = row and ns.ConflictUndecided and (ns.ConflictUndecided(row) and "yes" or "no") or "-"
		local out = ("yield=%s row=%s asked=%s"):format(tostring(ns.FeatureYieldedTo(c.feature) or "no"),
			row and "listed" or "none", asked)
		if c.feature == "questTalk" then out = out .. " box=" .. (box:GetAlpha() < 0.05 and "hidden" or "shown") end
		db.conflictPicks[LABEL .. ":" .. c.feature] = nil
		if ns.UpdateConflictHolds then ns.UpdateConflictHolds() end
		return out
	end,
	pins = {
		-- (Its version off: ours plays, its box as it is.)
		{ "feature=questTalk theirs=off", "yield=no row=listed asked=no box=shown" },
		{ "feature=shoulderCam theirs=off", "yield=no row=listed asked=no" },
		-- (On, no pick or Theirs: as before, ours stands aside; never asked.)
		{ "feature=questTalk theirs=on", "yield=Controller Forever row=listed asked=no box=shown" },
		{ "feature=shoulderCam theirs=on", "yield=Controller Forever row=listed asked=no" },
		-- (On, Ours: ours plays; its talk box hidden while Quest talk is on.)
		{ "feature=questTalk theirs=on pick=ours ours=on", "yield=no row=listed asked=no box=hidden" },
		{ "feature=questTalk theirs=on pick=ours ours=off", "yield=no row=listed asked=no box=shown" },
		{ "feature=shoulderCam theirs=on pick=ours", "yield=no row=listed asked=no" },
	},
})

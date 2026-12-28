-- What the game measures of a plate to keep plates apart (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-26-plate-stack-box.md):
--   python -I Tools/offline/run.py Tools/offline/platestackmatrix.lua [forever|retail] < /dev/null
-- Plates/PlateClicks.lua alone, on a stand-in plate that keeps the frame it was told.
--   shows: bar, name (alone), mark (a quest mark alone), nothing;
--   light: Quest Sense's on it or not; asleep: PlateSleep hid its frame;
--   when: calm, start (it faded before the fight, which starts), fight (it
--     fades in the fight), next (gone, and its plate given to the next unit);
--   addon: none, or one that draws the plates.
-- Outcome: own (the game's measure), none (nothing), plate (the plate alone).
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local function Cell(c)
	local locked, events, unitPlate = false, nil, nil
	GetTime = function() return 100 end
	InCombatLockdown = function() return locked end
	C_Timer = { After = function() end }
	NamePlateSetupOptions = {}
	C_NamePlate = { GetNamePlateForUnit = function(unit) return unit == "nameplate1" and unitPlate or nil end }
	hooksecurefunc = function() end
	CreateFrame = function(_, _, parent)
		local frame = { shown = true }
		if not parent then
			frame.RegisterEvent = function() end
			frame.SetScript = function(_, _, fn) events = fn end
			return frame
		end
		frame.CreateTexture = function() return { SetColorTexture = function() end, SetAllPoints = function() end } end
		frame.ClearAllPoints = function(self) self.all = nil end
		frame.SetAllPoints = function(self, to) self.all = to end
		frame.SetPoint, frame.SetSize = function() end, function() end
		frame.SetShown = function(self, on) self.shown = on end
		return frame
	end
	local ns = { isRetail = client == "retail", Reachable = function() return true end,
		PlateAsleep = function() return c.asleep == "yes" and not locked end, AddonUp = function() return false end,
		addonPlateAlpha = c.addon == "yes" and function() end or nil,
		plates = { HoverWanted = function() return false end, HoverNameWanted = function() return false end } }
	assert(loadfile("Plates/PlateClicks.lua"))("Cinematic", ns)
	local plate = { UnitFrame = {} }
	plate.box = plate
	function plate:SetStackingBoundsFrame(frame) self.box = frame end
	function plate:CanChangeHitTestPoints() return false end
	unitPlate = plate
	local function Start()
		events(nil, "PLAYER_REGEN_DISABLED")
		locked = true
	end
	if c.when == "fight" then Start() end
	if c.light == "yes" and ns.PlateStack then ns.PlateStack.Light(plate, true) end
	ns.PlateClicks.Update(plate, c.shows == "nothing" and 0 or 1, c.shows == "bar" and 1 or 0,
		c.shows == "name" and 1 or 0, c.shows == "mark" and 1 or 0)
	if c.when == "start" then Start() end
	if c.when == "next" then events(nil, "NAME_PLATE_UNIT_REMOVED", "nameplate1") end
	if plate.box == plate then return "own" end
	return not plate.box.shown and "none" or plate.box.all == plate and "plate" or "?"
end
-- luacheck: pop

dofile("Tools/offline/matrix.lua").Run({
	name = "plate-stack",
	fixed = { client = client },
	dims = { { "shows", { "bar", "name", "mark", "nothing" } }, { "light", { "no", "yes" } }, { "asleep", { "no", "yes" } },
		{ "when", { "calm", "start", "fight", "next" } }, { "addon", { "none", "yes" } } },
	cell = Cell,
	expect = function(c)
		if c.client == "retail" or c.addon == "yes" or c.when == "next" then return "own" end
		if c.shows == "bar" then return c.light == "yes" and "plate" or "own" end
		-- (A name alone takes no room: Tools/audits/2026-12-28-name-only-no-room.md.)
		-- (Asleep and calm: its frame is hidden, nothing measured already. With a light it had a box: that emptied.)
		if c.when == "calm" and c.asleep == "yes" and c.light == "no" then return "own" end
		return "none"
	end,
})

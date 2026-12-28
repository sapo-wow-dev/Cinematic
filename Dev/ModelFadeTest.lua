-- /cine debug modelfade: 3D models inside the frames we fade go with them
-- (FadeDetached.lua). A model doesn't take its frame's alpha, so its face stayed
-- up alone round a hidden frame (four addons in turn; Farmer's window, run qe48b).
-- Hands off, about a minute, one Reload if Polestar or ForeverAuras is off:
--   0 setup     Polestar set up by its ready recipe: its welcome window shut (it
--               covered every shot of run qa681), a guide open so it has targets
--   1 panel     a test panel with a model 4 deep, a dress-up model and one made
--               while it's hidden (the shared hook on the game's own methods);
--               and a ModelScene, which goes with its frame by itself (run q4f55).
--               Shot up, half way and hidden
--   2 auras     ForeverAuras' row hidden, with two models put in its frame the way
--               its model auras do it (made on UIParent, moved in, then given a
--               creature): one before the fade, one while hidden. (The user has
--               no model aura of their own.)
--   3 polestar  a row of Polestar's target list with its creature's model, hidden;
--               then Polestar writing its model's alpha as it does on a hover
--   4 left      every frame Cinematic has hidden now: any model still drawn; and
--               what the walk's question costs a frame
-- Into CinematicDB.modelFadeTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local BOAR = 113 -- (a creature every client has: Stonetusk Boar)

local function Alpha(model)
	return Steps.Show(model:GetAlpha())
end
local function Down(model)
	local a = Steps.Num(model:GetAlpha())
	return a ~= nil and a < 0.05
end
local function Up(model)
	local a = Steps.Num(model:GetAlpha())
	return a ~= nil and a > 0.95
end

local function ForceRow(key, state)
	ns.db.frameForce[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end
local ROWS = { "foreverauras", "plsTargets" }
local function Forced(r, key, state)
	if r.modelKept ~= r then
		r.modelKept = r
		for _, row in ipairs(ROWS) do
			r:Keep("force:" .. row, ns.db.frameForce["addon:" .. row] or "<nil>")
			local on = ns.db.addonFrames[row]
			r:Keep("on:" .. row, on == nil and "<nil>" or on)
		end
	end
	ns.SetAddonFramesOn(key, true)
	ForceRow("addon:" .. key, state)
end

local made = {} -- (what the test put on screen, hidden at the end)
local function Made(frame) made[#made + 1] = frame return frame end

ns.TestKit.Define({
	name = "modelfade",
	key = "modelFadeTest",
	title = "3D models fade test",
	about = "3D models inside a frame Cinematic hides are hidden with it: a test panel, ForeverAuras, Polestar",
	needs = "Out of combat, anywhere",
	files = { "FadeDetached.lua", "PortraitModels.lua" },
	-- (Its guides, map and quest data are addons of their own: off, its Start guide
	-- turned them on with a reload of its own, the user in run q74c1. On with it here.)
	addons = { "Polestar", "Polestar_Guides", "ForeverAuras" },
	addonsLater = { "Polestar_Guides_Alliance", "Polestar_Guides_Horde", "Polestar_Nav", "Polestar_Nav_EK",
		"Polestar_Nav_Kalimdor", "Polestar_QuestDB", "Polestar_ItemDB" },
	gamepad = false,
	putBack = function(extra)
		for _, row in ipairs(ROWS) do
			local on = extra["on:" .. row]
			if on ~= nil then
				if on == "<nil>" then on = nil end
				ns.db.addonFrames[row] = on
			end
			local force = extra["force:" .. row]
			if force ~= nil then ForceRow("addon:" .. row, force ~= "<nil>" and force or nil) end
		end
		for _, frame in ipairs(made) do frame:Hide() end
		wipe(made)
		return "rows as they were, the test's models hidden"
	end,
	steps = {
		{ key = "setup", title = "Polestar set up", seconds = 8, run = function(r)
			r:AddonReady("Polestar")
			local welcome = _G.PolestarWelcome
			r:Verdict(not (welcome and ns.Flag(welcome:IsShown())), "its welcome window is out of the shots")
		end },
		{ key = "panel", title = "a faded test panel", seconds = 12, run = function(r)
			local panel = Made(CreateFrame("Frame", nil, UIParent))
			panel:SetSize(640, 200)
			panel:SetPoint("CENTER")
			panel:SetFrameStrata("DIALOG") -- (over the addons' own windows)
			local back = panel:CreateTexture(nil, "BACKGROUND")
			back:SetAllPoints()
			back:SetColorTexture(0.1, 0.1, 0.12, 1)
			local function Spot(parent, i)
				local f = CreateFrame("Frame", nil, parent)
				f:SetSize(150, 190)
				f:SetPoint("LEFT", panel, "LEFT", 5 + (i - 1) * 158, 0)
				return f
			end
			local function Model(kind, parent, unit)
				local m = CreateFrame(kind, nil, parent)
				m:SetAllPoints(parent)
				if unit then m:SetUnit("player") else m:SetCreature(BOAR) end
				return m
			end
			local deep = Spot(CreateFrame("Frame", nil, CreateFrame("Frame", nil, panel)), 1)
			local model = Model("PlayerModel", deep, true)
			local dress = Model("DressUpModel", Spot(panel, 2), true)
			local lateSpot = Spot(panel, 3)
			local sceneOk, scene = pcall(function()
				local s = CreateFrame("ModelScene", nil, Spot(panel, 4))
				s:SetAllPoints()
				s:SetCameraPosition(4, 0, 1)
				s:SetCameraOrientationByYawPitchRoll(math.pi, 0, 0)
				local actor = s:CreateActor()
				actor:SetModelByUnit("player")
				return s
			end)
			r:Log("a ModelScene: " .. (sceneOk and "made" or tostring(scene)))
			r:Sleep(1)
			r:Shot("1 panel up: model, dress-up model, empty, ModelScene")
			panel:SetAlpha(0.4)
			ns.SyncDetached(panel)
			r:Sleep(0.3)
			r:Log(("half way: model %s, dress-up %s"):format(Alpha(model), Alpha(dress)))
			local half = Steps.Num(model:GetAlpha())
			r:Verdict(half ~= nil and math.abs(half - 0.4) < 0.02, "half way: the model 4 deep at the panel's alpha")
			panel:SetAlpha(0)
			ns.SyncDetached(panel)
			r:Sleep(0.3)
			local late = Model("PlayerModel", lateSpot)
			r:Log(("hidden: model %s, dress-up %s, late %s"):format(Alpha(model), Alpha(dress), Alpha(late)))
			r:Verdict(Down(model), "hidden: the model 4 deep")
			r:Verdict(Down(dress), "hidden: the dress-up model")
			r:Verdict(Down(late), "one made while hidden: hidden at once (the shared hook)")
			r:Shot("1 panel hidden: nothing of the four may show (nor the ModelScene)")
			panel:SetAlpha(1)
			ns.SyncDetached(panel)
			r:Sleep(0.3)
			r:Verdict(Up(model) and Up(dress) and Up(late), ("back: all three (%s, %s, %s)"):format(
				Alpha(model), Alpha(dress), Alpha(late)))
			r:Shot("1 panel back: all four")
			panel:Hide()
		end },
		{ key = "auras", title = "ForeverAuras' row hidden", seconds = 12, run = function(r)
			local root = _G.WeakAurasFrame
			if not root then return r:Fail("no WeakAurasFrame") end
			-- (As RegionTypes/Model.lua does it: the model from a pool on UIParent, then in.)
			local function Aura(x)
				local region = Made(CreateFrame("Frame", nil, root))
				region:SetSize(160, 160)
				region:SetPoint("CENTER", UIParent, "CENTER", x, 60)
				region:SetFrameStrata("DIALOG")
				local model = CreateFrame("PlayerModel", nil, UIParent)
				model:SetAllPoints(region)
				model:SetParent(region)
				model:SetCreature(BOAR)
				return model
			end
			Forced(r, "foreverauras", "show")
			local first = Aura(-120)
			r:Sleep(2.5)
			r:Verdict(Up(first), "row up: its model up (" .. Alpha(first) .. ")")
			r:Shot("2 aura model up", { behind = first })
			Forced(r, "foreverauras", "hide")
			r:Sleep(3)
			local second = Aura(120)
			r:Sleep(0.2)
			r:Log(("row hidden: frame %s, model %s, one made since %s"):format(Steps.Show(root:GetEffectiveAlpha()),
				Alpha(first), Alpha(second)))
			r:Verdict(Down(first), "row hidden: its model hidden")
			r:Verdict(Down(second), "one that comes up while hidden: hidden")
			r:Shot("2 aura models hidden")
			Forced(r, "foreverauras", "show")
			r:Sleep(2.5)
			r:Verdict(Up(first) and Up(second), "row back: both back (" .. Alpha(first) .. ", " .. Alpha(second) .. ")")
		end },
		{ key = "polestar", title = "Polestar's target list hidden", seconds = 14, run = function(r)
			-- (Made with the guide step's first name to target, in Polestar's own time.)
			local till = GetTime() + 10
			while not (_G.PolestarTargetRow1 and _G.PolestarTargetRow1.Model) and GetTime() < till do r:Sleep(0.5) end
			local row = _G.PolestarTargetRow1
			if not (row and row.Model) then return r:Skip("no PolestarTargetRow1 with a model made") end
			if InCombatLockdown() then return r:Skip("in combat: its row is secure") end
			-- (Out of the list's own hands for the step: shown with a creature.)
			local wasShown, wasModel = row:IsShown(), row.Model:IsShown()
			local function Hold()
				if not row:IsShown() then row:Show() end
				if not row.Model:IsShown() then row.Model:Show() end
			end
			Hold()
			if not wasModel then row.Model:SetCreature(BOAR) end
			r:Log(("its row 1: shown %s, its model %s, placed %s"):format(tostring(wasShown), tostring(wasModel),
				tostring(row:GetNumPoints() > 0)))
			Forced(r, "plsTargets", "show")
			r:Sleep(2.5)
			Hold()
			r:Verdict(Up(row.Model), "row up: its model up (" .. Alpha(row.Model) .. ")")
			r:Shot("3 Polestar row up", { behind = row })
			Forced(r, "plsTargets", "hide")
			-- (Its list took up to 5 s to go in run q3322: waited for, not timed.)
			r:WaitStable(function()
				local a = Steps.Num(row:GetEffectiveAlpha())
				return a ~= nil and a < 0.05
			end, 0.5, 8)
			Hold()
			r:Log(("hidden: row %s, model %s"):format(Steps.Show(row:GetEffectiveAlpha()), Alpha(row.Model)))
			r:Verdict(Down(row.Model), "row hidden: its model hidden")
			row.Model:SetAlpha(1) -- (TL.modelAlpha, as on a hover or a fight's end)
			r:Verdict(Down(row.Model), "Polestar writes its model up while hidden: held down")
			r:Shot("3 Polestar row hidden")
			Forced(r, "plsTargets", "show")
			r:Sleep(2.5)
			r:Verdict(Up(row.Model), "row back: its model back (" .. Alpha(row.Model) .. ")")
			if not InCombatLockdown() then
				row.Model:SetShown(wasModel)
				row:SetShown(wasShown)
			end
		end },
		{ key = "left", title = "every hidden frame", seconds = 2, run = function(r)
			local hidden, left, visited = 0, {}, 0
			for _, entry in ipairs(ns.managed) do
				-- (A texture or text has no such call and no models: run qa681 stopped here.)
				local read = ns.Reachable(entry.frame) and entry.frame.GetEffectiveAlpha
				local a = read and Steps.Num(read(entry.frame))
				if a and a <= 0.05 then
					hidden = hidden + 1
					ns.ModelsLeftUp(entry.frame, 0, left)
				end
			end
			r:Verdict(#left == 0, ("%d frames hidden now, models still drawn in them: %s"):format(hidden,
				#left > 0 and table.concat(left, ", ") or "none"))
			local start = debugprofilestop()
			for _, entry in ipairs(ns.managed) do visited = visited + (ns.DetachedWalkBench(entry.frame, true)) end
			local walk = debugprofilestop() - start
			start = debugprofilestop()
			for _ = 1, 10000 do UIParent:GetObjectType() end
			local ask = (debugprofilestop() - start) / 10000
			r:Log(("cost: every managed frame walked once, %d parts, %.2f ms; the new question %.5f ms a part, %.2f ms of that"):format(
				visited, walk, ask, ask * visited))
		end },
	},
})

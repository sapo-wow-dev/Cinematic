-- The frame census (FrameCensus.lua): who made each frame by the markers made at
-- ADDON_LOADED, hidden frames, nothing written to a frame, who sits on whom, the
-- order check, the cut, and the hover recorder.
--   python -I Tools/offline/run.py Tools/offline/census.lua < /dev/null
local load = dofile("Tools/offline/load.lua")
local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(got) .. ")")
end

for _, client in ipairs({ "forever", "retail" }) do
	local ns, wow = load(client, "CinematicDev.toc")
	print("-- " .. client)
	Check("markers made at load", ns.CensusMarkerCount() >= 1, true)

	-- Counting writes: a frame that notes any call that would change it.
	local writes = 0
	local function Spy(frame)
		for _, method in ipairs({ "SetAlpha", "Show", "Hide", "SetPoint", "ClearAllPoints", "SetParent", "SetScale", "EnableMouse", "SetShown" }) do
			local old = frame[method]
			frame[method] = function(self, ...) writes = writes + 1 return old(self, ...) end
		end
		return frame
	end

	-- the game's word on a frame's maker (stubbed: the stand-in has no AddOns folders):
	-- a name's first letters, and "made by it" for the ones that say so
	local realOwner = ns.FrameOwner
	local OWNERS = { AddonA = "AddonA", AddonB = "AddonB", AddonC = "AddonC", AddonD = "AddonD", AddonE = "AddonE" }
	local made = setmetatable({}, { __mode = "k" }) -- unnamed under UIParent: made by (the stack's word)
	ns.FrameOwner = function(frame)
		local name = frame:GetName()
		if name then
			for prefix, owner in pairs(OWNERS) do
				if name:find("^" .. prefix) then return owner, "made by it" end
			end
			if name:find("^Game") then return "game", "the game's global" end
			return nil
		end
		return made[frame], made[frame] and "made by it" or nil
	end

	_G.GameThing = CreateFrame("Frame", "GameThing", UIParent)
	wow.Fire("ADDON_LOADED", "Blizzard_Game")
	local a1 = Spy(CreateFrame("Frame", "AddonAMain", UIParent))
	local a2 = Spy(CreateFrame("Frame", "AddonAHidden", UIParent))
	a2:Hide()
	local a3 = Spy(CreateFrame("Frame", nil, a1)) -- unnamed, under a1
	local a4 = Spy(CreateFrame("Frame", nil, UIParent)) -- unnamed, under UIParent
	made[a4] = "AddonA"
	wow.Fire("ADDON_LOADED", "AddonA")
	local b1 = Spy(CreateFrame("Frame", "AddonBBar", UIParent))
	b1.GetNumPoints = function() return 1 end
	b1.GetPoint = function() return "TOPLEFT", a1, "BOTTOMLEFT", 0, -4 end
	wow.Fire("ADDON_LOADED", "AddonB")
	CreateFrame("Frame", "BlizzThing", UIParent)
	wow.Fire("ADDON_LOADED", "Blizzard_Test")
	-- made after the last marker (code that runs later: most of a UI): the name says whose
	local late = CreateFrame("Frame", "AddonALate", UIParent)
	-- a frame nothing says anything about
	local nobody = CreateFrame("Frame", "SomethingElse", UIParent)

	writes = 0
	local r = ns.CensusRun({ sync = true })
	Check("a result", type(r) == "table", true)
	local function Rec(f) return r and r.byFrame[f] end
	Check("A's main frame is A's", Rec(a1) and Rec(a1).owner, "AddonA")
	Check("A's main frame: by the game's word on its maker", Rec(a1) and Rec(a1).how, "name")
	Check("A's main frame is sure", Rec(a1) and Rec(a1).sure, true)
	Check("A's hidden frame is listed", Rec(a2) ~= nil, true)
	Check("A's hidden frame: shown = false", Rec(a2) and Rec(a2).shown, false)
	Check("A's unnamed frame under a frame is A's, by its parent", Rec(a3) and Rec(a3).owner, "AddonA")
	Check("A's unnamed frame: how", Rec(a3) and Rec(a3).how, "parent")
	Check("A's unnamed frame: not named", Rec(a3) and Rec(a3).named, false)
	Check("an unnamed frame under UIParent is A's by who made it", Rec(a4) and Rec(a4).owner, "AddonA")
	Check("B's frame is B's", Rec(b1) and Rec(b1).owner, "AddonB")
	Check("the game's frame is not listed", Rec(_G.GameThing), nil)
	Check("a Blizzard_ load's frame is not listed", Rec(_G.BlizzThing), nil)
	Check("a frame made after the last marker is its addon's (qe171: the marker order was wrong)", Rec(late) and Rec(late).owner, "AddonA")
	Check("a frame nothing says anything about is not listed", Rec(nobody), nil)
	Check("its anchor: B sits on A", Rec(b1) and Rec(b1).rel, "AddonAMain")
	local dependents = ns.CensusDependents(a1)
	Check("A's frame has one dependent", dependents and #dependents, 1)
	Check("the dependent is B's frame", dependents and dependents[1].frame, b1)
	Check("nothing was written to any frame", writes, 0)
	-- the marker bucket is kept as a note: how often it agrees with the word
	Check("the bucket note is counted", r.orderTotal >= 3, true)
	Check("the late frame's bucket (the last marker) disagrees: not trusted", r.orderTrusted, false)

	local dump = ns.CensusDump()
	Check("the dump: a header and a line a frame", dump and #dump == #r.frames + 1 and dump[1]:find("^H|1|") ~= nil, true)

	-- only the addons asked for
	local onlyB = ns.CensusRun({ sync = true, addons = { AddonB = true } })
	Check("only B: A's frame is not listed", onlyB.byFrame[a1], nil)
	Check("only B: B's frame is", onlyB.byFrame[b1] ~= nil, true)

	-- a guess (named after the addon, nothing more) is listed, not sure
	local namedOnly = CreateFrame("Frame", "AddonAGuessed", UIParent)
	local was = ns.FrameOwner
	ns.FrameOwner = function(frame)
		if frame == namedOnly then return "AddonA", "named after it" end
		return was(frame)
	end
	local guessed = ns.CensusRun({ sync = true })
	Check("a name-only owner is listed", guessed.byFrame[namedOnly] and guessed.byFrame[namedOnly].owner, "AddonA")
	Check("and not sure", guessed.byFrame[namedOnly] and guessed.byFrame[namedOnly].sure, false)
	ns.FrameOwner = was

	-- a frame that refuses addon code is listed and never asked more
	local refuser = CreateFrame("Frame", "AddonCRefuser", UIParent)
	wow.Fire("ADDON_LOADED", "AddonD")
	local realReach = ns.Reachable
	ns.Reachable = function(frame) return frame ~= refuser and realReach(frame) end
	local refused = ns.CensusRun({ sync = true })
	Check("a frame that refuses addon code is listed", refused.byFrame[refuser] ~= nil, true)
	Check("and marked", refused.byFrame[refuser] and refused.byFrame[refuser].refuses, true)
	Check("and not read further", refused.byFrame[refuser] and refused.byFrame[refuser].alpha, nil)
	ns.Reachable = realReach

	-- the log line
	Check("the result is kept", ns.CensusResult() == refused, true)
	ns.CensusClear()
	Check("and dropped on clear", ns.CensusResult(), nil)

	-- the hover recorder: a hidden frame that shows when the mouse is over another
	local flyout = CreateFrame("Frame", "AddonEFlyout", UIParent)
	flyout:Hide()
	local bar = CreateFrame("Frame", "AddonEBar", UIParent)
	wow.Fire("ADDON_LOADED", "AddonE")
	local hov = ns.CensusRun({ sync = true, addons = { AddonE = true } })
	Check("hover: the flyout is listed hidden", hov.byFrame[flyout] and hov.byFrame[flyout].shown, false)
	local under = {}
	_G.GetMouseFoci = function() return under end
	local timers = {}
	local realAfter = C_Timer.After
	-- luacheck: push ignore 122
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	-- luacheck: pop
	ns.CensusHover(true)
	Check("hover: on", ns.CensusHovering(), true)
	under[1] = bar
	ns.CensusPoll()
	flyout:Show() -- the bar's OnEnter shows it
	for _, fn in ipairs(timers) do fn() end
	Check("hover: the flyout is marked a hover reveal", hov.byFrame[flyout].reveal, "hover")
	Check("hover: and by which frame", hov.byFrame[flyout].revealBy, "AddonEBar")
	Check("hover: the bar counted as visited", hov.byFrame[bar].hovered, true)
	ns.CensusHover(false)
	Check("hover: off", ns.CensusHovering(), false)
	ns.FrameOwner = realOwner
	-- luacheck: push ignore 122
	C_Timer.After = realAfter
	-- luacheck: pop
end

if fails > 0 then
	print(fails .. " FAILED")
	os.exit(1)
end
print("ALL PASS")

-- Frame maps (FrameMaps.lua) and RowPeek's refs rows (UI/RowPeek.lua): a shipped
-- map becomes the rows a Support file's data makes, a guess stays off, the
-- out-of-date check, turning a scanned frame on and off, and a refs row's
-- outlines (looks, the cap, nothing shown on another addon's frame).
--   python -I Tools/offline/run.py Tools/offline/framemaps.lua < /dev/null
local load = dofile("Tools/offline/load.lua")
local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(got) .. ")")
end

for _, client in ipairs({ "forever", "retail" }) do
	local ns = load(client, "CinematicDev.toc")
	print("-- " .. client)
	ns.AddOnLoaded = function(addon) return addon == "MapAddon" end

	local before = #ns.ADDON_FRAMES
	ns.AddFrameMap({ addon = "MapAddon", version = "1.0", frames = {
		{ name = "MapAddonMain", row = "player" },
		{ name = "MapAddonBar1" }, { name = "MapAddonBar2" }, { name = "MapAddonBar3" },
		{ match = "^MapAddonPart%d+$", hookAlpha = true },
		{ name = "MapAddonGuess", sure = false },
	} })
	Check("a map's sure lines become rows, the guess does not", #ns.ADDON_FRAMES - before, 5)
	local row = ns.ADDON_FRAMES[before + 1]
	Check("a row has the shape a Support file's has", row.addon == "MapAddon" and row.names[1] == "MapAddonMain"
		and row.follows == "player" and row.hookAlpha == false and row.suite == "MapAddon", true)
	Check("a pattern line", ns.ADDON_FRAMES[before + 5].patterns[1], "^MapAddonPart%d+$")
	Check("hookAlpha carried", ns.ADDON_FRAMES[before + 5].hookAlpha, true)
	Check("keys are unique", ns.ADDON_FRAMES[before + 1].key ~= ns.ADDON_FRAMES[before + 2].key, true)
	Check("a bad map is ignored", pcall(ns.AddFrameMap, "no"), true)

	-- out of date: 4 named frames expected, 2 gone = half
	-- (the stand-in answers an unknown global with a stub: false stands for "not there")
	_G.MapAddonBar2, _G.MapAddonBar3 = false, false
	for _, name in ipairs({ "MapAddonMain", "MapAddonBar1" }) do CreateFrame("Frame", name, UIParent) end
	local status = ns.FrameMapStatus("MapAddon")
	Check("2 of 4 gone: out of date", status and status.stale, true)
	Check("the missing are named", status and #status.missing, 2)
	CreateFrame("Frame", "MapAddonBar2", UIParent)
	Check("1 of 4 gone: 25%, not over: fits", ns.FrameMapStatus("MapAddon").stale, false)
	CreateFrame("Frame", "MapAddonBar3", UIParent)
	Check("none gone: fits", ns.FrameMapStatus("MapAddon").stale, false)
	Check("an addon not loaded: no status", ns.FrameMapStatus("NotLoaded"), nil)
	Check("the addons with a map", ns.FrameMapAddons()[1], "MapAddon")

	-- yours: turn a scanned frame on, off
	CreateFrame("Frame", "MapAcceptMe", UIParent)
	Check("an unnamed frame can't be turned on", (ns.FrameMapAccept("MapAddon", nil)), false)
	local ok = ns.FrameMapAccept("MapAddon", "MapAcceptMe", "player")
	Check("a named frame turns on", ok, true)
	Check("it fades as an added frame", ns.db.extraFrames.MapAcceptMe, true)
	Check("it follows the row asked", ns.ROW_FALLBACK["extra:MapAcceptMe"], "player")
	Check("saved account-wide", ns.db.frameMaps.MapAddon.MapAcceptMe, "player")
	Check("accepted", ns.FrameMapAccepted("MapAddon", "MapAcceptMe"), true)
	Check("a row that isn't one is not followed", (function()
		CreateFrame("Frame", "MapAcceptTwo", UIParent)
		ns.FrameMapAccept("MapAddon", "MapAcceptTwo", "own row")
		return ns.ROW_FALLBACK["extra:MapAcceptTwo"] == "own row"
	end)(), false)
	ns.FrameMapRemove("MapAddon", "MapAcceptMe")
	Check("turned off: not an extra frame", ns.db.extraFrames.MapAcceptMe, nil)
	Check("turned off: not kept", ns.FrameMapAccepted("MapAddon", "MapAcceptMe"), false)

	-- RowPeek refs rows
	local function Row()
		local r = CreateFrame("Frame", nil, UIParent)
		r.mouse = false
		r.IsMouseOver = function(self) return self.mouse end
		return r
	end
	local rowA, rowB = Row(), Row()
	local frames = {}
	for i = 1, 8 do
		frames[i] = CreateFrame("Frame", i == 1 and "RefsKept" or nil, UIParent)
		frames[i]:Show()
	end
	local shown, hidden = frames[2], CreateFrame("Frame", nil, UIParent)
	hidden:Hide()
	hidden.GetPoint = function() return "TOPLEFT", UIParent, "TOPLEFT", 0, 0 end -- (default anchor: unplaced)
	local looks = {}
	for i = 1, 8 do looks[i] = { frame = frames[i], look = i == 1 and "on" or i == 2 and "off" or "dep", keep = i == 1 } end
	table.insert(looks, 3, { frame = hidden, look = "off" })
	ns.PeekRegisterRefs(rowA, function() return looks end, "scan")
	ns.PeekRegisterRefs(rowB, function() return { { frame = shown, look = "off", word = "Found, not turned on yet" } } end, "scan")
	rowA:Show()
	rowB:Show()
	rowA.mouse = true
	ns.PeekPoll()
	local out1 = ns.PeekOutline(1)
	Check("a refs row: the first outline", out1 and out1:IsShown(), true)
	local count = 0
	for i = 1, 12 do
		local out = ns.PeekOutline(i)
		if out and out:IsShown() then count = count + 1 end
	end
	Check("at most 6 outlines of 9 refs (one unplaced hidden skipped)", count, 6)
	Check("a frame we manage is kept up by name", ns.peekFrames and ns.peekFrames.RefsKept, true)
	Check("another addon's frame is not kept up by name", ns.peekFrames and ns.peekFrames[shown:GetName() or "?"], nil)
	rowA.mouse = false
	rowB.mouse = true
	ns.PeekPoll()
	local _, word = ns.PeekOutline(1)
	Check("the word of the second row", word, "Found, not turned on yet")
	local second = ns.PeekOutline(2)
	Check("only one outline now", second == nil or not second:IsShown(), true)
	Check("nothing kept up by name now", ns.peekFrames, nil)
	ns.PeekForget(rowB)
	ns.PeekPoll()
	Check("a forgotten row: nothing", (ns.PeekOutline(1)) == nil or not (ns.PeekOutline(1)):IsShown(), true)
	-- bound again (a pooled row): the new frames at once
	rowB.mouse = true
	ns.PeekRegisterRefs(rowB, function() return { { frame = frames[4], look = "on" } } end, "scan")
	ns.PeekPoll()
	Check("a pooled row bound again: outlines the new frame", (ns.PeekOutline(1)) ~= nil and (ns.PeekOutline(1)):IsShown(), true)
	rowB.mouse = false
	ns.PeekPoll()
	-- a frame that refuses an anchor to it (q11ef: "Anchoring disallowed ... forbidden aspects"): no outline, no error
	local refuser = CreateFrame("Frame", nil, UIParent)
	refuser:Show()
	local realReach = ns.Reachable
	ns.Reachable = function(frame) return frame ~= refuser and realReach(frame) end
	local rowC = Row()
	rowC:Show()
	rowC.mouse = true
	ns.PeekRegisterRefs(rowC, function() return { { frame = refuser, look = "on" } } end, "refuser")
	local okPoll = pcall(ns.PeekPoll)
	Check("a refusing frame: the poll does not error", okPoll, true)
	local refOut = ns.PeekOutline(1)
	Check("a refusing frame: no outline", refOut == nil or not refOut:IsShown(), true)
	ns.Reachable = realReach
	rowC.mouse = false
	ns.PeekPoll()
end


if fails > 0 then
	print(fails .. " FAILED")
	os.exit(1)
end
print("ALL PASS")

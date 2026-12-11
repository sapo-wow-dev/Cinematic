-- Controller Forever holding a game frame at 0 (its Edit Layout Off, its XP
-- Ring over the XP bar, Hide Your Frame in a Party): CineMode lets that frame
-- go to it, and goes over its frames again only when what it holds changes
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-cf-off-changes.md):
--   python -I Tools/offline/run.py Tools/offline/cfoffmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cfoffmatrix.lua forever --base <ref>
-- A stand-in of its Layout as v3.9.68 has it (Layout.lua:4627-4761): Edit
-- Layout's X calls a local toggleOff (never gameWindowToggle), which tells
-- its Split Frames (:4654); setRingHidesXP runs on every XP gain and
-- applyFrameInGroup on every roster change, each returning early when
-- nothing changed. Each cell: what happens to a frame CineMode fades (via:
-- how it's held; change: whether the call changes anything for it), after
-- the call(s) and CineMode's next look; and how many whole frames rebuilds
-- (ns.frameYieldStamp bumps) the calls asked for. Right: the frame left to
-- it exactly while it holds it, and one rebuild per real change, none for
-- the 20 XP gains or roster changes that change nothing.

local client = arg and arg[1] or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
	-- (Real hooks only on the stand-in's tables.)
	local plain = hooksecurefunc
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_cfHook") then
			local old = target[method]
			target[method] = function(...)
				local a = old(...)
				fn(...)
				return a
			end
			return
		end
		return plain(target, method, fn)
	end
end)
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")

ns.Print = function() end
ns.db.handleFrames = true
ns.db.handleAddonFrames = true -- (the test frames are "extra:" ones)
ns.MarkChatHolders = function() end
pcall(ns.SyncSwitches)

-- The stand-in Controller Forever: its Layout's holds and its Split Frames.
local db = { gameWindowsOff = {} }
rawset(_G, "ControllerForeverDB", db)
local game = { ringHid = false, groupHid = false, inGroup = false }
local split = { _cfHook = true }
function split.playerFrameChanged() end
local layout = { _cfHook = true, RING_HIDE_FRAME = "CFOffRing0", GROUP_HIDE_FRAME = "CFOffGroup0" }
function layout.gameWindowOff(name)
	return db.gameWindowsOff[name] == true or (game.groupHid and name == layout.GROUP_HIDE_FRAME)
		or (game.ringHid and name == layout.RING_HIDE_FRAME) or false
end
local function ToggleOff(name) -- (Layout.lua:4627: a local, Edit Layout's X)
	if db.gameWindowsOff[name] then db.gameWindowsOff[name] = nil else db.gameWindowsOff[name] = true end
	local sf = rawget(_G, "ControllerForever").SplitFrames
	if sf and sf.playerFrameChanged then pcall(sf.playerFrameChanged) end
end
function layout.gameWindowToggle(f) ToggleOff(f:GetName()) end
function layout.setRingHidesXP(want)
	want = want and true or false
	if want == game.ringHid then return want end
	game.ringHid = want
	return want
end
function layout.applyFrameInGroup()
	local want = game.inGroup
	if want == game.groupHid then return want end
	game.groupHid = want
	local sf = rawget(_G, "ControllerForever").SplitFrames
	if sf and sf.playerFrameChanged then pcall(sf.playerFrameChanged) end
	return want
end
rawset(_G, "ControllerForever", { Layout = layout, SplitFrames = split, Skins = { _cfHook = true } })
local IsLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "ControllerForever" or IsLoaded(name) end -- luacheck: ignore 122
wow.Fire("ADDON_LOADED", "ControllerForever")

local function Managed(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame and not entry.removed then return entry end
	end
	return nil
end

local n = 0
local function Made(name)
	local frame = CreateFrame("Frame", name, UIParent)
	ns.AddFoundFrame(frame, "extra:" .. name, false, false)
	return frame
end

-- Back to nothing held, through its own calls (as the game would), so the
-- support file has seen it before the cell counts.
local function Reset()
	for name in pairs(db.gameWindowsOff) do db.gameWindowsOff[name] = nil end
	game.inGroup = false
	layout.setRingHidesXP(false)
	layout.applyFrameInGroup()
	split.playerFrameChanged()
	pcall(ns.SyncSwitches)
end

local CALLS = 20 -- (XP gains, roster changes)

Matrix.Run({
	name = "cf-off-changes",
	fixed = { client = client },
	dims = {
		{ "via", { "editLayout", "toggle", "ring", "group" } },
		{ "start", { "free", "held" } }, -- (held: it holds the window already)
		{ "change", { "yes", "no" } },   -- (no: Off / On on a window not ours; a call that changes nothing)
	},
	cell = function(c)
		Reset()
		n = n + 1
		layout.RING_HIDE_FRAME, layout.GROUP_HIDE_FRAME = "CFOffRing" .. n, "CFOffGroup" .. n
		local name = (c.via == "ring" and layout.RING_HIDE_FRAME) or (c.via == "group" and layout.GROUP_HIDE_FRAME)
			or ("CFOffWindow" .. n)
		local frame = Made(name)
		if not Managed(frame) then return "not faded at the start" end
		local window = (c.change == "yes" or c.via == "ring" or c.via == "group") and frame
			or CreateFrame("Frame", "CFOffOther" .. n, UIParent)
		local function Act(hold)
			if c.via == "editLayout" then
				ToggleOff(window:GetName())
				pcall(ns.SyncSwitches)
			elseif c.via == "toggle" then
				layout.gameWindowToggle(window)
				pcall(ns.SyncSwitches)
			else
				if c.via == "group" then game.inGroup = hold end
				for _ = 1, CALLS do
					if c.via == "ring" then layout.setRingHidesXP(hold) else layout.applyFrameInGroup() end
					pcall(ns.SyncSwitches)
				end
			end
		end
		if c.start == "held" then Act(true) end
		local stamp = ns.frameYieldStamp or 0
		-- (The call: Off from free, On from held; for the XP Ring and the party
		-- hide with change=no, the same state again.)
		local hold = c.start == "free"
		if c.change == "no" and (c.via == "ring" or c.via == "group") then hold = c.start == "held" end
		Act(hold)
		-- (CineMode's next scan picks a frame up again unless it's left to it.)
		if not Managed(frame) then ns.AddFoundFrame(frame, "extra:" .. name, false, false) end
		local ours = Managed(frame) and "faded" or (ns.FrameYieldedTo(frame) and "left" or "unmanaged")
		return ("ours=%s rebuilds=%d"):format(ours, (ns.frameYieldStamp or 0) - stamp)
	end,
	pins = {
		-- (It holds ours from now on: left to it, one rebuild.)
		{ "start=free change=yes", "ours=left rebuilds=1" },
		-- (It lets ours go: ours again, one rebuild.)
		{ "start=held change=yes", "ours=faded rebuilds=1" },
		-- (Off / On on a window not ours: its holds changed, one rebuild; ours kept.)
		{ "via=editLayout change=no", "ours=faded rebuilds=1" },
		{ "via=toggle change=no", "ours=faded rebuilds=1" },
		-- (XP gains and roster changes that change nothing: no rebuild, ours as it was.)
		{ "via=ring change=no start=free", "ours=faded rebuilds=0" },
		{ "via=group change=no start=free", "ours=faded rebuilds=0" },
		{ "via=ring change=no start=held", "ours=left rebuilds=0" },
		{ "via=group change=no start=held", "ours=left rebuilds=0" },
	},
})

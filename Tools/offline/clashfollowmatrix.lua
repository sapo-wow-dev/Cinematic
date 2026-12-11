-- A support file's own follow of a frame kept through a clash row's picks,
-- every state (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-clash-follow-keeps-support.md):
--   python -I Tools/offline/run.py Tools/offline/clashfollowmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/clashfollowmatrix.lua forever --base <ref>
-- Another addon fights a faded frame: Conflicts.lua's clash row, picked
-- Theirs. A support file follows the frame's own alpha too (none, followed
-- by the watch, or hooked: at once). Then the row stays Theirs, goes Ours,
-- or Ours and back to Theirs; the clash is kept or forgotten (the dev test's
-- clean-up: CineMode fades the frame again). Each cell, the frame after:
-- yielded to the addon or not, CineMode following its own alpha (own) or
-- not, and their SetAlpha on it while faded put back at once or not.
-- Right: the support file's follow is the support file's, whatever the row
-- did; the row's own follow (Ours) lasts only while it's picked.

local client = arg and arg[1] or "forever"
local stack = ""
local THEM = "Interface/AddOns/OtherFader/Fader.lua:12: in function 'Tick'\n"
local OURS = "Interface/AddOns/Cinematic/Frames.lua:440: in function 'ApplyAlpha'\n"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	debugstack = function() return stack end
	-- (Real hooks only on the test frames: the rest of the stand-in as before.)
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_clashTest") then
			local old = target[method]
			target[method] = function(...)
				old(...)
				fn(...)
			end
		end
	end
end)
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")

ns.Print = function() end
ns.db.handleFrames = true
ns.db.handleAddonFrames = true -- (the test frames are "extra:" ones)
ns.MarkChatHolders = function() end
pcall(ns.SyncSwitches)

local function Managed(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame and not entry.removed then return entry end
	end
	return nil
end

-- A frame faded by CineMode, fought by OtherFader till its clash is found.
local n = 0
local function Clashed()
	n = n + 1
	local name = "ClashFollowFrame" .. n
	local frame = CreateFrame("Frame", name, UIParent)
	rawset(frame, "_clashTest", true)
	frame._alpha = 1
	frame.SetAlpha = function(self, alpha) self._alpha = alpha end
	frame.GetAlpha = function(self) return self._alpha end
	ns.AddFoundFrame(frame, "extra:" .. name, false, false)
	local entry = Managed(frame)
	if not entry then return nil, "not faded" end
	ns.SetEntryAlpha(entry, 0)
	for _ = 1, ns.CLASH_PUTBACKS + 2 do
		stack = THEM
		frame:SetAlpha(1)
		stack = OURS
		ns.framesResetWatch[entry] = true
		pcall(ns.FramesWatch, nil, false)
		if frame._alpha ~= 0 then ns.SetEntryAlpha(entry, 0) end
	end
	for _, row in ipairs(ns.CONFLICTS) do
		if row.key == "clash:" .. name then return frame, name, row end
	end
	return nil, "no row"
end

Matrix.Run({
	name = "clash-follow-keeps-support",
	fixed = { client = client },
	dims = {
		{ "support", { "none", "follow", "followHook" } },
		{ "picks", { "theirs", "ours", "oursThenTheirs" } },
		{ "after", { "kept", "forgotten" } },
	},
	cell = function(c)
		local frame, name, row = Clashed()
		if not frame then return "no clash: " .. tostring(name) end
		if c.support == "follow" then
			ns.FollowOwnAlpha({ name })
		elseif c.support == "followHook" then
			ns.FollowOwnAlpha({ name }, true)
		end
		if c.picks ~= "theirs" then ns.SetConflictPick(row, "ours") end
		if c.picks == "oursThenTheirs" then ns.SetConflictPick(row, "theirs") end
		if c.after == "forgotten" then ns.ForgetClash(name) end
		pcall(ns.SyncSwitches)
		local yielded = ns.FrameYieldedTo(frame)
		if not Managed(frame) and not yielded then ns.AddFoundFrame(frame, "extra:" .. name, false, false) end
		local entry = Managed(frame)
		if not entry then return ("yield=%s unmanaged"):format(tostring(yielded or "no")) end
		ns.SetEntryAlpha(entry, 0)
		stack = THEM
		frame:SetAlpha(1)
		stack = OURS
		return ("yield=%s own=%s set=%s"):format(tostring(yielded or "no"), entry.ownAlpha and "yes" or "no",
			frame._alpha == 0 and "putBack" or "left")
	end,
	pins = {
		-- (Theirs, kept: the frame is the addon's, CineMode lets it go.)
		{ "after=kept", "yield=OtherFader unmanaged" },
		-- (Ours, kept: CineMode fades it and follows their SetAlpha at once.)
		{ "picks=ours after=kept", "yield=no own=yes set=putBack" },
		-- (Forgotten: CineMode fades it as before the clash, the support
		-- file's follow as that file set it: none, the watch's (their set
		-- left till the next pass), or at once.)
		{ "after=forgotten support=none", "yield=no own=no set=left" },
		{ "after=forgotten support=follow", "yield=no own=yes set=left" },
		{ "after=forgotten support=followHook", "yield=no own=yes set=putBack" },
	},
})

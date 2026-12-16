-- An addon's frame fighting CineMode's fade, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-16-addon-fight-meter.md):
--   python -I Tools/offline/run.py Tools/offline/addonfightmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/addonfightmatrix.lua forever --base <ref>
-- A faded frame of an Addons > Loaded row has its alpha set by its addon, a few
-- times (before: 0, 2, 3 or 6 times already), the row with or without
-- hookAlpha, with nothing saved for the row or a saved fight at Auto (both),
-- Ours or Theirs on Addons > Conflicts, the addon setting it once a pass or
-- hammering it (31 times a second).
-- Each cell: what the player sees right after the addon's next set (the frame
-- flashes back to the addon's alpha or CineMode's fade holds), and for the
-- hammering, how many of 31 sets flashed. A frame let go (Theirs) is "yielded".
-- Right (the user, 2026-12-11/16): a row whose frame is hooked holds at once
-- (as before); a frame that keeps fighting (3 in a minute) is followed at once
-- from then on; Theirs lets it go; Ours never eases off; Auto eases off a
-- frame hammered more than 30 a second.

local client = arg and arg[1] or "forever"
local n = 0
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_fightMatrix") then
			local old = target[method]
			target[method] = function(...)
				old(...)
				fn(...)
			end
		end
	end
	-- luacheck: pop
end)
ns.db.handleFrames, ns.db.handleAddonFrames = true, true
ns.MarkChatHolders, ns.Print = function() end, function() end
if ns.ConflictsChanged then ns.ConflictsChanged = function() end end

local FOLDER = "FightAddon"
local Matrix = dofile("Tools/offline/matrix.lua")

-- (A row's hookAlpha is read at load: the hooked rows are a real one with it.)
local HOOKED
for _, known in ipairs(ns.ADDON_FRAMES) do
	if known.hookAlpha and known.names and known.names[1] and known.addon then HOOKED = HOOKED or known end
end
assert(HOOKED, "no row with hookAlpha")

local function Cell(c)
	n = n + 1
	local key, name, folder
	if c.row == "hooked" then
		key, name, folder = HOOKED.key, HOOKED.names[1], HOOKED.addon
	else
		key, name, folder = "fightMatrix" .. n, "FightMatrixFrame" .. n, FOLDER
		table.insert(ns.ADDON_FRAMES, { key = key, addon = folder, label = "Fight matrix " .. n, short = "Fight matrix",
			about = "its frame", names = { name }, addon_loaded = true, loaded = true })
	end
	if ns.ForgetFightNames then ns.ForgetFightNames() end
	-- (A fight saved at login for this row, with its pick: only the new code reads it.)
	if type(ns.db.addonFights) == "table" then
		ns.db.addonFights[key] = nil
		ns.db.conflictPicks[folder .. ":fight:" .. key] = nil
		if c.saved ~= "none" then
			ns.db.addonFights[key] = folder
			ns.db.conflictPicks[folder .. ":fight:" .. key] = c.saved ~= "both" and c.saved or nil
		end
	end
	local frame = CreateFrame("Frame", name, UIParent)
	rawset(frame, "_fightMatrix", true)
	frame._alpha = 1
	frame.SetAlpha = function(self, alpha) self._alpha = alpha end
	frame.GetAlpha = function(self) return self._alpha end
	ns.AddFoundFrame(frame, "addon:" .. key, true, false)
	local entry
	for _, each in ipairs(ns.managed) do
		if each.frame == frame then entry = each end
	end
	if not entry then return "yielded" end
	ns.SetEntryAlpha(entry, 0)
	pcall(ns.SyncSwitches)
	local function Pass()
		if not (ns.EntryHooked and ns.EntryHooked(entry)) and ns.SyncOwnAlphas then pcall(ns.SyncOwnAlphas) end
		if entry.applied ~= 0 or frame._alpha ~= 0 then ns.SetEntryAlpha(entry, 0) end
	end
	for _ = 1, c.before do
		frame:SetAlpha(1)
		Pass()
	end
	frame:SetAlpha(1)
	local first = frame._alpha == 0 and "held" or "flash"
	Pass()
	if c.rate == "slow" then return "first=" .. first end
	local flashes = 0
	for _ = 1, 31 do
		frame:SetAlpha(1)
		if frame._alpha ~= 0 then flashes = flashes + 1 end
	end
	return ("first=%s burst=%s"):format(first, flashes == 0 and "held" or flashes == 31 and "all-flash" or "some-flash")
end

Matrix.Run({
	name = "addon-fight",
	fixed = { client = client },
	dims = {
		{ "row", { "hooked", "polled" } },
		{ "saved", { "none", "both", "ours", "theirs" } },
		{ "before", { "0", "2", "3", "6" } },
		{ "rate", { "slow", "fast" } },
	},
	cell = function(c)
		c.before = tonumber(c.before)
		return Cell(c)
	end,
	pins = {
		-- (Theirs: the frames are let go, the addon has them.)
		{ "saved=theirs", "yielded" },
		-- (A hooked row: held at once, as before; Auto lets a frame hammered at
		-- more than 30 a second be for a few seconds, Ours never does.)
		{ "row=hooked saved=none rate=slow", "first=held" },
		{ "row=hooked saved=both rate=slow", "first=held" },
		{ "row=hooked saved=ours rate=slow", "first=held" },
		{ "row=hooked saved=none rate=fast", "first=held burst=some-flash" },
		{ "row=hooked saved=both rate=fast", "first=held burst=some-flash" },
		{ "row=hooked saved=ours rate=fast", "first=held burst=held" },
		-- (A polled row with nothing saved: it flashes until it has fought 3
		-- times, then it is followed at once; hammered, the 3rd promotes it.)
		{ "row=polled saved=none before=0 rate=slow", "first=flash" },
		{ "row=polled saved=none before=2 rate=slow", "first=flash" },
		{ "row=polled saved=none before=3 rate=slow", "first=held" },
		{ "row=polled saved=none before=6 rate=slow", "first=held" },
		{ "row=polled saved=none before=0 rate=fast", "first=flash burst=all-flash" },
		{ "row=polled saved=none before=2 rate=fast", "first=flash burst=some-flash" },
		{ "row=polled saved=none before=3 rate=fast", "first=held burst=some-flash" },
		{ "row=polled saved=none before=6 rate=fast", "first=held burst=some-flash" },
		-- (A polled row saved at a login before: followed at once from the start.)
		{ "row=polled saved=both rate=slow", "first=held" },
		{ "row=polled saved=ours rate=slow", "first=held" },
		{ "row=polled saved=both rate=fast", "first=held burst=some-flash" },
		{ "row=polled saved=ours rate=fast", "first=held burst=held" },
	},
})

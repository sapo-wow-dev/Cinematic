-- The own-alpha list (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/ownalphalist.lua < /dev/null
-- ns.SyncOwnAlphas (every frame with EllesmereUI / FlareUI, ns.syncEveryFrame)
-- walks a short list of the entries that set their own alpha, not every
-- managed entry (a player's profile, 2026-12-23). The list is kept between
-- frames, so it must follow the managed list: a frame found later, a frame
-- let go, the whole list swapped. Frames here are NOT hooked, so the sync is
-- the only thing following them: an entry.baseAlpha that moves shows it ran.
-- Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	hooksecurefunc = function() end -- (no hooks: only the sync follows these)
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function Tile(name)
	local frame = CreateFrame("Frame", name, UIParent)
	frame._alpha = 1
	frame.SetAlpha = function(self, alpha) self._alpha = alpha end
	frame.GetAlpha = function(self) return self._alpha end
	return frame
end
local function EntryOf(frame)
	for _, each in ipairs(ns.managed) do
		if each.frame == frame then return each end
	end
end

ns.db.handleFrames = true
ns.MarkChatHolders = function() end
local first, plain, later = Tile("OwnListFirst"), Tile("OwnListPlain"), Tile("OwnListLater")
ns.FadeWithRow("party", "party", { "OwnListFirst" }, true, false)
ns.FadeWithRow("party", "bars", { "OwnListPlain" }, false, false)
pcall(ns.BuildManagedList)
local a, p = EntryOf(first), EntryOf(plain)
Check("the first frame is managed, as its own", a and a.ownAlpha)
Check("the plain frame is managed, not its own", p and not p.ownAlpha)
if not (a and p) then
	print("setup failed")
	os.exit(1)
end

-- 1. The sync follows the own-alpha frame, and only that one.
first:SetAlpha(0.6)
plain:SetAlpha(0.6)
ns.SyncOwnAlphas()
Check("own frame: its new alpha taken as its base", math.abs((a.baseAlpha or 0) - 0.6) < 0.01, a.baseAlpha)
Check("plain frame: left alone by the sync", (p.baseAlpha or 1) == 1, p.baseAlpha)

-- 2. A frame found later joins the list (a scan after the list was kept).
ns.FadeWithRow("party", "party", { "OwnListLater" }, true, false)
pcall(ns.BuildManagedList)
local b = EntryOf(later)
Check("a later frame is managed, as its own", b and b.ownAlpha)
if b then
	later:SetAlpha(0.3)
	ns.SyncOwnAlphas()
	Check("a later frame: followed by the next sync", math.abs((b.baseAlpha or 0) - 0.3) < 0.01, b.baseAlpha)
end

-- 3. The managed list swapped for another table (as the checks do).
local saved = ns.managed
local swapped = { a }
ns.managed = swapped
first:SetAlpha(0.8)
ns.SyncOwnAlphas()
Check("swapped list: its own frame followed", math.abs((a.baseAlpha or 0) - 0.8) < 0.01, a.baseAlpha)
later:SetAlpha(0.1)
ns.SyncOwnAlphas()
Check("swapped list: a frame not in it not followed", b and math.abs((b.baseAlpha or 0) - 0.1) > 0.01, b and b.baseAlpha)
ns.managed = saved

-- 4. A frame let go (removed from the list, same table, one shorter).
for i = #ns.managed, 1, -1 do
	if ns.managed[i] == a then table.remove(ns.managed, i) end
end
first:SetAlpha(0.2)
ns.SyncOwnAlphas()
Check("removed: no longer followed", math.abs((a.baseAlpha or 0) - 0.2) > 0.01, a.baseAlpha)
later:SetAlpha(0.5)
ns.SyncOwnAlphas()
Check("removed one, the rest still followed", b and math.abs((b.baseAlpha or 0) - 0.5) < 0.01, b and b.baseAlpha)

-- 5. Debug watch on: the whole walk, the own ones still followed.
ns.alphaWatch = true
later:SetAlpha(0.45)
pcall(ns.SyncOwnAlphas)
ns.alphaWatch = nil
Check("alpha watch: own frame still followed", b and math.abs((b.baseAlpha or 0) - 0.45) < 0.01, b and b.baseAlpha)

print(fails == 0 and "all checks passed" or (fails .. " check(s) failed"))
os.exit(fails == 0 and 0 or 1)

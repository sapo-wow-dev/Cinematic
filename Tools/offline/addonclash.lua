-- Addon clash check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/addonclash.lua < /dev/null
-- Another addon setting a frame's alpha back while CineMode fades it: the two
-- fight and it flashes. Frames.lua counts the put-backs, Conflicts.lua listens
-- to the frame's SetAlpha callers and names the addon, adds a Frames row on
-- Addons > Conflicts picked Theirs (CineMode lets the frame go) with one chat
-- line, and Ours follows their SetAlpha at once. Also: the game's own code
-- never makes a row, fewer put-backs than the count never listen, a stack
-- with Blizzard_ and our folders is skipped. Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)
-- (The stacks as the game writes them, the file in brackets, our hook's own
-- lines first: without both, the finder named no one in game from v2.1.51 on
-- and passed here, found 2026-12-15.)
local THEM = "[Interface/AddOns/OtherFader/Fader.lua]:12: in function 'Tick'\n"
local GAME = "[Interface/AddOns/Blizzard_UnitFrame/PlayerFrame.lua]:80: in function 'Update'\n"
local OURS = "[Interface/AddOns/Cinematic/Frames.lua]:440: in function 'ApplyAlpha'\n"
local HOOK = "[Interface/AddOns/Cinematic/Checks.lua]:50: in function <Interface/AddOns/Cinematic/Checks.lua:49>\n"
	.. "[Interface/AddOns/Cinematic/Conflicts.lua]:395: in function <Interface/AddOns/Cinematic/Conflicts.lua:380>\n"
	.. "[C]: in function 'SetAlpha'\n"
local stack = OURS

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	debugstack = function() return HOOK .. stack end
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

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local printed = {}
local oldPrint = ns.Print
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.db.handleFrames = true
ns.db.handleAddonFrames = true -- (the test frames are "extra:" ones)
ns.MarkChatHolders = function() end

local function TestFrame(name)
	local frame = CreateFrame("Frame", name, UIParent)
	rawset(frame, "_clashTest", true)
	frame._alpha = 1
	frame.SetAlpha = function(self, alpha) self._alpha = alpha end
	frame.GetAlpha = function(self) return self._alpha end
	ns.AddFoundFrame(frame, "extra:" .. name, false, false)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then return frame, entry end
	end
	return frame, nil
end
local function Managed(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame and not entry.removed then return entry end
	end
	return nil
end
-- Their set (with its stack), then our put-back: a faded frame's pass.
local function Fight(frame, entry, who, times)
	for _ = 1, times do
		stack = who
		frame:SetAlpha(1)
		stack = OURS
		ns.framesResetWatch[entry] = true -- (the watch, as the pass would)
		pcall(ns.FramesWatch, nil, false)
		if entry.applied ~= 0 or frame._alpha ~= 0 then
			ns.SetEntryAlpha(entry, 0)
		end
	end
end

-- 0. Whose stack.
-- (Our own code the nearest caller, a Show hook putting the fade back: no
-- one, not the addon under it. Was "OtherFader" till the audit 2026-12-10,
-- the user's OK: card Tools/audits/2026-12-10-clash-owner-ours.md.)
Check("owner: ours above the game and theirs names no one", ns.ClashOwnerOf(OURS .. GAME .. THEM) == nil)
Check("owner: their folder past our hook's lines and the game's", ns.ClashOwnerOf(HOOK .. GAME .. THEM) == "OtherFader")
Check("owner: backslashes", ns.ClashOwnerOf("Interface\\AddOns\\OtherFader\\x.lua:1") == "OtherFader")
Check("owner: the game's and ours named no one", ns.ClashOwnerOf(OURS .. GAME) == nil)

-- 1. An addon fights a faded frame: named, a row, Theirs, one chat line.
local frame, entry = TestFrame("ClashTestFrame")
Check("frame faded by CineMode", entry ~= nil)
if not entry then
	print("1 check(s) failed")
	os.exit(1)
end
ns.SetEntryAlpha(entry, 0)
pcall(ns.SyncSwitches) -- (as in game: the switches seen once before)
Fight(frame, entry, THEM, ns.CLASH_PUTBACKS - 1)
Check("fewer put-backs than the count: no row yet", ns.db.clashesFound.ClashTestFrame == nil)
Fight(frame, entry, THEM, 1)
-- (Listening now: their next two calls name them.)
stack = THEM
frame:SetAlpha(1)
frame:SetAlpha(1)
stack = OURS
Check("found: saved", ns.db.clashesFound.ClashTestFrame == "OtherFader", tostring(ns.db.clashesFound.ClashTestFrame))
local row
for _, each in ipairs(ns.CONFLICTS) do
	if each.key == "clash:ClashTestFrame" then row = each end
end
Check("found: a Frames row on Conflicts", row and row.group == "frames" and row.addon == "OtherFader")
Check("found: picked Theirs, saved", row and select(2, ns.ConflictPick(row)) and ns.ConflictPick(row) == "theirs")
Check("found: not asked at login", row and not ns.ConflictUndecided(row))
-- (Run q22e5: a found row with no pick at a reload opened the window over
-- the game. A found row is never asked, pick or none.)
do
	local saved = row and ns.db.conflictPicks[row.id]
	if row then ns.db.conflictPicks[row.id] = nil end
	Check("found: not asked at login with its pick gone", row and not ns.ConflictUndecided(row))
	if row then ns.db.conflictPicks[row.id] = saved end
end
-- (The window's line for one row: "1 thing", not "1 things", run q22e5.)
do
	local okShow, shown = pcall(ns.ShowConflicts, true)
	local win = rawget(_G, "CinematicConflicts")
	local text = win and win.sub and win.sub.GetText and win.sub:GetText() or ""
	local one = 0
	for _, each in ipairs(ns.CONFLICTS) do if each.addon then one = one + 1 end end
	Check("window: one row reads \"1 thing\"", okShow and shown and (one ~= 1 or (text:find("1 thing ", 1, true)
		and not text:find("things", 1, true))), not okShow and shown or (one .. " row(s): " .. text))
	-- (It pops up at login over the game: it names Cinematic, user 2026-12-10.)
	local brand = win and win.brand and win.brand.GetText and win.brand:GetText()
	Check("window: says Cinematic on it", brand == "Cinematic", tostring(brand))
	-- (Only Cinematic is gold; the title under it white, the user 2026-12-10.)
	local function Rgb(s)
		if not (s and s.GetTextColor) then return end
		local r, g, b = s:GetTextColor()
		return r and ("%.2f %.2f %.2f"):format(r, g, b)
	end
	local brandRgb, titleRgb = Rgb(win and win.brand), Rgb(win and win.title)
	-- (The stand-in may say white whatever was set: tell colors only where it sticks.)
	local swatch = win and win.CreateFontString and win:CreateFontString()
	if swatch and swatch.SetTextColor then pcall(swatch.SetTextColor, swatch, 0.25, 0.5, 0.75) end
	if Rgb(swatch) ~= "0.25 0.50 0.75" then brandRgb = nil end
	if brandRgb and titleRgb then
		Check("window: Cinematic gold, the title under it white", brandRgb == "1.00 0.82 0.00"
			and titleRgb == "1.00 1.00 1.00", brandRgb .. " / " .. titleRgb)
	else
		print("SKIP window: colors (no text colors offline)")
	end
	-- (In the welcome window's title font: bigger than our own title.)
	-- (GetFont's size is its 2nd value: an "a and b:GetFont()" keeps only the 1st.)
	local brandSize, titleSize
	if win and win.brand and win.brand.GetFont then brandSize = select(2, win.brand:GetFont()) end
	if win and win.title and win.title.GetFont then titleSize = select(2, win.title:GetFont()) end
	-- (The shared stand-in's GetFont always says 12, whatever SetFont set:
	-- the size can be told only where SetFont sticks.)
	local probe = win and win.CreateFontString and win:CreateFontString()
	local sticks = probe and probe.SetFont and (pcall(probe.SetFont, probe, "Fonts\\FRIZQT__.TTF", 31))
		and select(2, probe:GetFont()) == 31
	if brandSize and titleSize and sticks then
		Check("window: Cinematic as big as the welcome's title", brandSize > titleSize, brandSize .. " vs " .. titleSize)
	else
		print("SKIP window: Cinematic's size (no fonts offline)")
	end
	if win then win:Hide() end
end
Check("found: one chat line naming both", #printed == 1 and printed[1]:find("OtherFader", 1, true)
	and printed[1]:find("ClashTestFrame", 1, true), printed[1])
Check("Theirs: the frame is yielded to them", ns.FrameYieldedTo(frame) == "OtherFader")
-- (In game the pass that lets it go runs on its timer unless woken: q3b44
-- waited up to 5 s, still flashing. Here the pass is called by hand, so the
-- wake itself is what's checked.)
Check("Theirs: the frames pass woken at once", ns.framesWake == "addon clash", tostring(ns.framesWake))
local synced, why = pcall(ns.SyncSwitches)
Check("Theirs: CineMode let it go", Managed(frame) == nil, not synced and why or nil)

-- 2. Ours: faded again, their SetAlpha followed at once (no flash).
if row then
	ns.SetConflictPick(row, "ours")
	Check("Ours: not yielded", ns.FrameYieldedTo(frame) == nil)
	pcall(ns.SyncSwitches)
	if not Managed(frame) then ns.AddFoundFrame(frame, "extra:ClashTestFrame", false, false) end
	local again = Managed(frame)
	Check("Ours: faded again, following their alpha", again and again.ownAlpha)
	if again then
		ns.SetEntryAlpha(again, 0)
		stack = THEM
		frame:SetAlpha(1)
		stack = OURS
		Check("Ours: their set put straight back to 0", frame._alpha == 0, frame._alpha)
	end
	-- Hold (a clash row's method): the frame held at 0 stays held when the half-second holds loop
	-- runs: a clash row has no hide list, and the loop let its frame go within 0.5 s
	-- (the audit of 2026-12-19, 094e34a6).
	ns.SetFrameMethod(row, "hold")
	Check("Hold: the frame is held at 0 by the pick", frame._alpha == 0, frame._alpha)
	ns.UpdateConflictHolds()
	ns.UpdateConflictHolds()
	ns.UpdateConflictHolds()
	Check("Hold: still held after the holds loop runs again", frame._alpha == 0, frame._alpha)
	ns.SetFrameMethod(row, "auto")
	ns.UpdateConflictHolds()
	Check("Hold: let go when the method goes back to auto", frame._alpha ~= 0, frame._alpha)
	ns.SetConflictPick(row, "theirs")
	Check("back to Theirs: yielded again", ns.FrameYieldedTo(frame) == "OtherFader")
	-- Forgotten (the dev test's clean-up): faded again, found again.
	ns.ForgetClash("ClashTestFrame")
	Check("forgotten: not yielded, not saved", ns.FrameYieldedTo(frame) == nil
		and ns.db.clashesFound.ClashTestFrame == nil)
	pcall(ns.SyncSwitches)
	if not Managed(frame) then ns.AddFoundFrame(frame, "extra:ClashTestFrame", false, false) end
	local back = Managed(frame)
	Check("forgotten: CineMode fades it as before", back and not back.ownAlpha)
	if back then
		ns.SetEntryAlpha(back, 0)
		Fight(frame, back, THEM, ns.CLASH_PUTBACKS)
		stack = THEM
		frame:SetAlpha(1)
		frame:SetAlpha(1)
		stack = OURS
		Check("forgotten: found again", ns.db.clashesFound.ClashTestFrame == "OtherFader" and #printed == 2, #printed)
	end
end

-- 3. The game's own code fighting: listened to, no row.
local game, gameEntry = TestFrame("ClashGameFrame")
ns.SetEntryAlpha(gameEntry, 0)
Fight(game, gameEntry, GAME, ns.CLASH_PUTBACKS + 14)
Check("the game's own code: no row", ns.db.clashesFound.ClashGameFrame == nil)
Check("the game's own code: no chat line", #printed == 2, #printed)

-- 3b. The dev test's cost count (ns.clashStats): put-backs, flags, stacks.
ns.clashStats = { counted = 0, idle = 0, listened = 0, listenMs = 0, flagged = {}, byFrame = {} }
local costed, costEntry = TestFrame("ClashCostFrame")
ns.SetEntryAlpha(costEntry, 0)
Fight(costed, costEntry, THEM, ns.CLASH_PUTBACKS)
stack = THEM
costed:SetAlpha(1)
stack = OURS
local st = ns.clashStats
Check("cost count: put-backs and flags", st.counted >= ns.CLASH_PUTBACKS and st.byFrame.ClashCostFrame
	and st.flagged[1] == "ClashCostFrame", ("%d counted, flagged %s"):format(st.counted, tostring(st.flagged[1])))
Check("cost count: listened calls timed", st.listened >= 1, st.listened)
ns.clashStats = nil

-- 4. Off for the A/B: nothing found.
ns.clashOff = true
local off, offEntry = TestFrame("ClashOffFrame")
ns.SetEntryAlpha(offEntry, 0)
Fight(off, offEntry, THEM, ns.CLASH_PUTBACKS + 3)
stack = THEM
off:SetAlpha(1)
off:SetAlpha(1)
Check("clashOff: nothing found", ns.db.clashesFound.ClashOffFrame == nil)
ns.clashOff = nil

ns.Print = oldPrint
print(fails == 0 and "all checks passed" or (fails .. " check(s) failed"))
os.exit(fails == 0 and 0 or 1)

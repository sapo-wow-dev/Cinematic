-- The in-game notchfit step's own sum (Dev/CardEventsTest.lua,
-- ns.CardTestNotchWant) on a real run's numbers, Forever, queue q0b3c,
-- 2026-12-12 (Tools/tests/card-events-tab.md): each card's words as logged,
-- and how it came out. PASS or FAIL per card.
--   python -I Tools/offline/run.py Tools/offline/notchfitwant.lua < /dev/null
-- luacheck: push ignore 111 112 113
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
-- luacheck: pop
local fails = 0
for _, row in ipairs({ -- left, right, size, full, letterbox, letters, how it came out
	{ 1061, 1369, 37, 37.2, 0.05, 26, "full" },
	{ 1061, 1706, 37, 37.2, 0.05, 55, "full" },
	{ 1061, 1822, 43, 59.5, 0.08, 55, "smaller" },
	{ 409, 1426, 27, 59.5, 0.08, 128, "smaller" },
	{ 1061, 1810, 16, 37.2, 0.05, 160, "smaller" },
	-- (Not from the run: half as long again as the last, too long for any readable size.)
	{ 1061, 1061 + 749 * 1.5, 16, 37.2, 0.05, 240, "stays" },
}) do
	local l, r, size, full, bar, letters, came = unpack(row)
	local want = ns.CardTestNotchWant(r - l, size, full, 1200 * bar / 2, 34.4, 819, 1015, 1835, 1200, 0.64)
	if want ~= came then fails = fails + 1 end
	print(("%s %d letters, %d%% letterbox: %s (came out %s)"):format(want == came and "PASS" or "FAIL", letters, bar * 100, want, came))
end
if fails > 0 then os.exit(1) end

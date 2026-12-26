-- Options.lua still carries the gamepad menu's call sites (a - and + on sliders, the cursor's list asked to look again).
-- Run:  python -I Tools/offline/run.py Tools/offline/padoptionslines.lua forever < /dev/null
-- Why: Options.lua is edited by several sessions at once; a session committing its own staged copy can silently drop
-- these lines (commit 79bcec3c), and the in-game test would only show it as sliders the cursor can't stand on.
-- Proves: the ns.PadSliderSteps call and 4 ns.PadRescan calls are in Options.lua (hub Select, FolderTabs, PageTabsBelow
-- and a lazy page's FirstShow), and the Slider() one follows ns.SkinSlider. Not here: that they work (padsliders, padrescan).
-- luacheck: ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local f = assert(io.open("Options.lua", "rb"))
local text = f:read("*a")
f:close()
local function Count(pattern)
	local n = 0
	for _ in text:gmatch(pattern) do n = n + 1 end
	return n
end
-- (2026-12-26: was two; the Mouseover page's frame picker, whose scroll bar was the other, went with bda94b27.)
Check("ns.PadSliderSteps called once (slider)", Count("ns%.PadSliderSteps%(") == 1, Count("ns%.PadSliderSteps%("))
Check("ns.PadRescan called three times (hub Select, FolderTabs, PageTabsBelow)",
	Count("if ns%.PadRescan then ns%.PadRescan%(%) end") == 3, Count("if ns%.PadRescan then ns%.PadRescan%(%) end"))
Check("the slider's steps follow ns.SkinSlider", text:find("ns%.SkinSlider%(slider%)[^\n]*\n%s*ns%.PadSliderSteps%(slider%)") ~= nil)
Check("FirstShow rescans only a page made before", text:find("if wasMade and ns%.PadRescan then ns%.PadRescan%(%) end") ~= nil)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)

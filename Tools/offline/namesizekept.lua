-- Names' sizes for settings saved before a change to them: PlateParts' Solve on a plate's name, over every mix of the
-- size settings, zoom, UI scale and screen, one line a mix group, to compare between two copies of the repo.
--   python -I Tools/offline/run.py Tools/offline/namesizekept.lua forever < /dev/null   (in each copy; the sums must match)
-- 2026-12-29: Name Style's Size and distance rebuilt with nobody's names resized (Tools/tests/player-names-look.md).
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client)
local db = ns.GetDB and ns.GetDB() or ns.db
local ui, tried = 0.64, 0
UIParent.GetEffectiveScale = function() return ui end
for _, by in ipairs({ "fixed", "zoom", "flat" }) do
	for _, screen in ipairs({ { 1440, 0.53 }, { 1440, 0.64 }, { 1440, 1 }, { 1080, 0.71 }, { 1080, 1 }, { 2160, 0.64 } }) do
		local sum, count = 0, 0
		ui = screen[2]
		for _, zoom in ipairs({ 0, 1, 4, 9, 15, 28 }) do
			for _, out in ipairs({ false, true }) do
				for _, step in ipairs({ 0.5, 0.67, 0.8, 1 }) do
					for _, least in ipairs({ { 14, true }, { 14, false }, { 6, false }, { 25, false } }) do
						for _, most in ipairs({ 12, 24, 80 }) do
							for _, px in ipairs({ 8, 14, 20, 40 }) do
								for _, raise in ipairs({ { -45, -38 }, { 0, -38 } }) do
									db.plateNameSizeBy, db.plateNameCloseY, db.plateNameFarY = by, raise[1], raise[2]
									local mul = px / 20
									local size, y, drawn = ns.PlateNameSolve({ rowMul = mul, pxPer = 17.5 * mul * ui * screen[1] / 768, scaleRatio = 1,
										minPx = least[1], minSoft = least[2], maxPx = most }, true, nil, { zoom = zoom, out = out, farStep = step })
									count = count + 1
									sum = (sum * 31 + math.floor(size * 10000 + 0.5) + y * 7 + (drawn or 0) * 13) % 1000000007
								end
							end
						end
					end
				end
			end
		end
		tried = tried + count
		print(("%s, %d at %.2f: %d names, sum %d"):format(by, screen[1], ui, count, sum))
	end
end
print(("%d names worked out"):format(tried))
for _, w in ipairs(wow and wow.warnings or {}) do print("WARN " .. tostring(w)) end

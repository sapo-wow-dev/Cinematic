-- The previews' places (ns.PreviewScene, UI/CardKit.lua): every place cut to every shape a preview or a screen can
-- have is never stretched, stays inside its painting (no frame, no logo) and fills one side of it.
--   python -I Tools/offline/run.py Tools/offline/previewscenes.lua < /dev/null
local ns = { L = setmetatable({}, { __index = function(_, key) return key end }) }
assert(loadfile("UI/CardKit.lua"))("Cinematic", ns)
local fails, tried = 0, 0
local file, l, r, t, b
local texture = { SetTexture = function(_, path) file = path end, SetTexCoord = function(_, ...) l, r, t, b = ... end }
for name, place in pairs(ns.PREVIEW_SCENES) do
	for _, shape in ipairs({ 0.6, 1, 4 / 3, 16 / 10, 16 / 9, 21 / 9, 560 / 190, 32 / 9, 6 }) do
		for _, at in ipairs({ { false, false }, { 0, 0 }, { 0.5, 0.71 }, { 1, 1 }, { 0.4, 0.5 } }) do
			tried = tried + 1
			ns.PreviewScene(texture, name, shape, at[1] or nil, at[2] or nil)
			local got = (r - l) / (b - t) * 16 / 9
			local inside = l >= place[2] - 1e-9 and r <= place[3] + 1e-9 and t >= place[4] - 1e-9 and b <= place[5] + 1e-9
			local full = math.abs((r - l) - (place[3] - place[2])) < 1e-9 or math.abs((b - t) - (place[5] - place[4])) < 1e-9
			if math.abs(got - shape) > 1e-6 or not inside or not full or not file:find(place[1], 1, true) then
				fails = fails + 1
				print(("FAIL %s at %.2f: %.3f, inside %s, full %s"):format(name, shape, got, tostring(inside), tostring(full)))
			end
		end
	end
end
print(("previewscenes: %d cuts, %d failed"):format(tried, fails))
if fails > 0 then error("previewscenes failed", 0) end

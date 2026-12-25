-- Number boxes that show words fit them (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/boxwords.lua <forever|retail>
-- Options.lua's BoxLine capped every box at 6 letters, so Letterbox Style's
-- How long read "With t" at 0 ("With the UI"). The stand-in here keeps the
-- game's cap (SetMaxLetters cuts SetText) and measures 7 px a letter; every
-- box on every page then shows its whole text and is wide enough for it.
-- Says PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local boxes = {}
local ns = dofile("Tools/offline/load.lua")(client, nil, function(wow)
	local M = wow.Methods
	function M:SetMaxLetters(n) self._maxLetters = n boxes[#boxes + 1] = self end
	local setText = M.SetText
	function M:SetText(text)
		if self._kind == "EditBox" then self._whole = text end
		if self._kind == "EditBox" and self._maxLetters and self._maxLetters > 0 and type(text) == "string" then
			text = text:sub(1, self._maxLetters)
		end
		setText(self, text)
	end
	function M:HasFocus() return false end
	function M:GetStringWidth() return 7 * #tostring(self._text or "") end
	local setSize = M.SetSize
	function M:SetSize(w, h, ...)
		self._w = w
		if setSize then return setSize(self, w, h, ...) end
	end
end)
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

if ns.MakeLazyPages then ns.MakeLazyPages("boxwords test") end
-- (Letterbox Style's How long is a slider since 2026-12-26: every number box, whichever they are.)
local read, words = 0, 0
for _, box in ipairs(boxes) do
	if rawget(box, "settingKey") and box.Refresh then
		box:Refresh()
		local text, whole = box:GetText(), rawget(box, "_whole")
		if type(whole) == "string" and whole ~= "" then
			read = read + 1
			if whole:find("%a%a") then words = words + 1 end
			if text ~= whole or (box._w or 0) < 7 * #whole then
				Check(false, ("%s: %q cut from %q, box %s wide"):format(tostring(box.settingKey), tostring(text), whole, tostring(box._w)))
			end
		end
	end
end
Check(read > 20, ("every number box reads whole (%d, %d of them words)"):format(read, words))
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)

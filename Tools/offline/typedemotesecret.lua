-- The typed-emote note on every chat edit box (Camera/Camera.lua, the OnTextChanged hook) with the box's text
-- secret (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/typedemotesecret.lua < /dev/null
-- 2026-12-16 (bug B72, v2.1.59, Forever): after opening Guild & Communities (J) in a battleground (what made
-- the text secret is not known) GetText() was secret; the hook indexed it (":match") on every keystroke: "attempt to index a secret string value" x80,
-- Camera.lua:1658, and the error guard stopped Cinematic until a /reload. Known error:
-- chat-edit-box-secret-text. The stand-in secret errors on any index, as the game does. PASS or FAIL per check.

local function Refuse() error("attempt to index a secret string value", 2) end
local SECRET = setmetatable({}, { __index = Refuse, __tostring = Refuse, __concat = Refuse })
local box
-- luacheck: push ignore 111 112 113 121 122
dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(value) return rawequal(value, SECRET) end
	box = CreateFrame("EditBox", "ChatFrame1EditBox")
	ChatFrame1EditBox = box
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local fn = box:GetScript("OnTextChanged")
Check("0: the chat box has the hook", type(fn) == "function")
if fn then
	box.GetText = function() return SECRET end
	local ok, err = pcall(fn, box)
	Check("1: secret text: no error", ok, err)
	box.GetText = function() return "/dance" end
	ok, err = pcall(fn, box)
	Check("2: plain text still read", ok, err)
	box.GetText = function() return nil end
	ok, err = pcall(fn, box)
	Check("3: no text: no error", ok, err)
end
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end

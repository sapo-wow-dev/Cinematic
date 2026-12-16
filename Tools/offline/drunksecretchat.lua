-- DrunkCamTest's chat listener with a secret chat line (offline):
--   python -I Tools/offline/run.py Tools/offline/drunksecretchat.lua < /dev/null
-- 2026-12-16: DrunkLevel compared a secret msg (DrunkCamTest.lua:253). Known
-- error: drunkcam-secret-chat-line. The stand-in secret errors on ==, find, tostring.
local function Refuse() error("a secret was used", 2) end
local SECRET = setmetatable({}, { __tostring = Refuse, __concat = Refuse, __eq = Refuse, __lt = Refuse, __le = Refuse })
local listener
-- luacheck: push ignore 111 112 113 121 122
dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(v) return rawequal(v, SECRET) end
	local Create = CreateFrame
	CreateFrame = function(...)
		local f = Create(...)
		local reg = f.RegisterEvent
		f.RegisterEvent = function(self, ev, ...)
			if debug.getinfo(2, "S").source:find("DrunkCamTest", 1, true) and ev:find("^CHAT_MSG") then _G.__drunkRegs = (_G.__drunkRegs or 0) + 1 end
			return reg and reg(self, ev, ...)
		end
		local set = f.SetScript
		f.SetScript = function(self, what, fn)
			if what == "OnEvent" and debug.getinfo(fn, "S").source:find("DrunkCamTest", 1, true) then listener = fn end
			return set and set(self, what, fn)
		end
		_G.__frames = _G.__frames or {}
		_G.__frames[#_G.__frames + 1] = f
		return f
	end
end)
-- luacheck: pop
local good, err = pcall(listener, nil, "CHAT_MSG_SYSTEM", SECRET)
print((good and "PASS " or "FAIL ") .. "the drunk listener survived a secret chat line" .. (good and "" or (" (" .. tostring(err) .. ")")))
local early = _G.__drunkRegs or 0
print((early == 0 and "PASS " or "FAIL ") .. "no chat event registered at load (" .. early .. ")")
os.exit((good and early == 0) and 0 or 1)

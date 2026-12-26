-- Camera > Auto Cams: the words typed for a trigger of yours (an emote, a zone...) are saved as the box is let go of. By then
-- its line can be another trigger's (a camera picked meanwhile) or no one's: they belong to the one they were typed for. The
-- audit kit's matrix, 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/autocamtypematrix.lua [forever|retail] < /dev/null
-- Each cell: what the first trigger and the one on the other camera watch for after.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
end)
RunTimers()
local db = ns.GetDB()
db.cameraModes, db.cameraAuto, db.cameraScenes, db.cameraTriggers, db.cameraScriptsPage = true, true, true, true, true
ns.OpenOptions("Camera/Cameras")
RunTimers()
if not ns.autoCams then ns.MakeLazyPages("autocamtypematrix") end
RunTimers()
local A = ns.autoCams
local function Src(lib) return tostring(ns.TriggerField(lib, "src")) end
-- The box of the open camera's first trigger of yours (its line's one with words to type).
local function Box()
	for _, frame in ipairs(wow.frames) do
		local parent = frame.GetScript and frame:GetScript("OnEditFocusLost") and frame:GetParent()
		if parent and rawget(parent, "fit") and rawget(parent, "when") then return frame end
	end
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "autocam-type-" .. client,
	fixed = { client = client },
	dims = { { "leave", { "enter", "escape", "camera", "removed" } }, { "typed", { "new", "same" } }, { "other", { "emote", "none" } } },
	cell = function(c)
		local one = A.AddKind("emote", "cozy")
		ns.SetTriggerField(one, "src", "emote:wave")
		local two = c.other == "emote" and A.AddKind("emote", "fish") or nil
		if two then ns.SetTriggerField(two, "src", "emote:bow") end
		A.Show("camera", "cozy")
		RunTimers()
		A.P.Open(A.Starts, true)
		A.P.Layout()
		local box = Box()
		local out = "no box"
		if box then
			local text, focused = "wave", true
			box.SetText = function(_, t) text = tostring(t) end
			box.GetText = function() return text end
			box.HasFocus = function() return focused end
			box.ClearFocus = function(self)
				if not focused then return end
				focused = false
				self:GetScript("OnEditFocusLost")(self)
			end
			local gained = box:GetScript("OnEditFocusGained")
			if gained then gained(box) end
			if c.typed == "new" then text = "/dance" end
			if c.leave == "enter" then box:GetScript("OnEnterPressed")(box)
			elseif c.leave == "escape" then box:GetScript("OnEscapePressed")(box)
			elseif c.leave == "camera" then
				A.Show("camera", "fish")
				A.P.Layout()
				box:ClearFocus()
			else
				for _, each in ipairs(A.Model().cozy) do if each.lib == one then A.Remove(each) break end end
				A.P.Layout()
				box:ClearFocus()
			end
			out = (ns.IsLibTrigger(one) and Src(one) or "gone") .. (two and " / " .. Src(two) or "")
		end
		for _, lib in ipairs({ one, two }) do
			for _, cam in ipairs({ "cozy", "fish" }) do
				for _, each in ipairs(A.Model()[cam]) do if each.lib == lib then A.Remove(each) break end end
			end
		end
		RunTimers()
		return out
	end,
	expect = function(c)
		local one = c.leave == "removed" and "gone" or c.typed == "new" and c.leave ~= "escape" and "emote:dance" or "emote:wave"
		return one .. (c.other == "emote" and " / emote:bow" or "")
	end,
})

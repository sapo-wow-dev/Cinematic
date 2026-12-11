-- A found clash row's words in the player's language, every state (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-clash-row-words.md):
--   python -I Tools/offline/run.py Tools/offline/clashwordsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/clashwordsmatrix.lua forever --base <ref>
-- Another addon fights a faded frame (Conflicts.lua's clash finder): its row
-- on Addons > Conflicts has a line on what it is (about) and its own words
-- for Theirs and Ours (tips). Each cell: the conflicts window's card line
-- (about) or a pick button's tooltip line (tipTheirs, tipOurs), for a found
-- clash row or a support file's own row (static), with the language's
-- translation there (translated: a stand-in "XX:" one) or not (english).
-- Right: a translation there is shown; none, the English words.

local client = arg and arg[1] or "forever"
local stack = ""
local THEM = "Interface/AddOns/OtherFader/Fader.lua:12: in function 'Tick'\n"
local OURS = "Interface/AddOns/Cinematic/Frames.lua:440: in function 'ApplyAlpha'\n"

-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
	debugstack = function() return stack end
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
local Matrix = dofile("Tools/offline/matrix.lua")

ns.Print = function() end
ns.db.handleFrames = true
ns.db.handleAddonFrames = true -- (the test frames are "extra:" ones)
ns.MarkChatHolders = function() end
pcall(ns.SyncSwitches)

local KEYS = {
	"%s sets this frame's fade too. With both fading it, it flashed",
	"%s fades this frame, and CineMode leaves it alone.",
	"CineMode fades this frame, on top of what %s sets, so it doesn't flash.",
	"Matrix row words",
	"Matrix theirs words.",
	"Matrix ours words.",
}
local static = ns.AddConflict({ key = "matrixWords", addon = "MatrixAddon", label = "Matrix row", group = "frames",
	noBoth = true, about = "Matrix row words", theirs = function() return true end,
	tips = { theirs = "Matrix theirs words.", ours = "Matrix ours words." } })

local function Managed(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame and not entry.removed then return entry end
	end
	return nil
end

-- A frame faded by CineMode, fought by OtherFader till its clash row is made.
local n = 0
local function ClashRow()
	n = n + 1
	local name = "ClashWordsFrame" .. n
	local frame = CreateFrame("Frame", name, UIParent)
	rawset(frame, "_clashTest", true)
	frame._alpha = 1
	frame.SetAlpha = function(self, alpha) self._alpha = alpha end
	frame.GetAlpha = function(self) return self._alpha end
	ns.AddFoundFrame(frame, "extra:" .. name, false, false)
	local entry = Managed(frame)
	if not entry then return nil, "not faded" end
	ns.SetEntryAlpha(entry, 0)
	for _ = 1, ns.CLASH_PUTBACKS + 2 do
		stack = THEM
		frame:SetAlpha(1)
		stack = OURS
		ns.framesResetWatch[entry] = true
		pcall(ns.FramesWatch, nil, false)
		if frame._alpha ~= 0 then ns.SetEntryAlpha(entry, 0) end
	end
	for _, row in ipairs(ns.CONFLICTS) do
		if row.key == "clash:" .. name then return row end
	end
	return nil, "no row"
end

-- What the window shows for the row: its card's line, or a pick's tooltip.
local function Shown(row, part)
	local all = ns.CONFLICTS
	ns.CONFLICTS = { row }
	local ok, err = pcall(ns.ShowConflicts, true)
	ns.CONFLICTS = all
	if not ok then return "window: " .. tostring(err) end
	local card
	for _, frame in ipairs(wow.frames) do
		if type(frame) == "table" and rawget(frame, "picks") and rawget(frame, "about")
			and frame.picks.row == row then card = frame end
	end
	if not card then return "no card" end
	if part == "about" then return card.about:GetText() end
	local pick = part == "tipTheirs" and "theirs" or "ours"
	local lines = {}
	local oldAdd = GameTooltip.AddLine
	rawset(GameTooltip, "AddLine", function(_, text) lines[#lines + 1] = text end)
	for _, b in ipairs(card.picks.buttons) do
		if b.pick == pick then
			local fn = b:GetScript("OnEnter")
			if fn then pcall(fn, b) end
		end
	end
	rawset(GameTooltip, "AddLine", oldAdd)
	return lines[1] or "no tip"
end

Matrix.Run({
	name = "clash-row-words",
	fixed = { client = client },
	dims = {
		{ "row", { "clash", "static" } },
		{ "lang", { "english", "translated" } },
		{ "part", { "about", "tipTheirs", "tipOurs" } },
	},
	cell = function(c)
		for _, key in ipairs(KEYS) do rawset(ns.L, key, c.lang == "translated" and ("XX:" .. key) or nil) end
		local row, why = static, nil
		if c.row == "clash" then row, why = ClashRow() end
		if not row then return "no row: " .. tostring(why) end
		local text = Shown(row, c.part)
		for _, key in ipairs(KEYS) do rawset(ns.L, key, nil) end
		if type(text) ~= "string" then return "nothing" end
		if text:find("XX:", 1, true) then return "translated" end
		if text:find("OtherFader", 1, true) or text:find("Matrix", 1, true) then return "english" end
		return "other: " .. text
	end,
	pins = {
		{ "lang=english", "english" },
		{ "lang=translated", "translated" },
	},
})

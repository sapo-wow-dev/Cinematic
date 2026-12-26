-- Mouseover: a group's Delete with a name half typed in its box. The box lets go of its words after the group is gone: they
-- must not become the name of the group that takes its place. The audit kit's matrix, 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/hoverdeletematrix.lua [forever|retail] < /dev/null
-- Each cell: whether the other groups kept their names, and which is gone.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() InCombatLockdown = function() return false end end)
local db = ns.db
db.mouseover = true
ns.BumpSettings()
ns.MakeLazyPages("hoverdeletematrix")
local P = ns.showPages["Mouseover groups"]
local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end
local start = Copy(ns.GetHoverGroups and ns.GetHoverGroups() or db.hoverGroups)
local function Names()
	local out = {}
	for i, group in ipairs(db.hoverGroups) do out[i] = tostring(group.name) end
	return out
end
local function LineOf(index)
	for _, frame in ipairs(wow.frames) do
		if rawget(frame, "delete") and rawget(frame, "name") and rawget(frame, "body") and rawget(frame, "index") == index then return frame end
	end
	-- (No index on the line: the order they were made in.)
	local n = 0
	for _, frame in ipairs(wow.frames) do
		if rawget(frame, "delete") and rawget(frame, "name") and rawget(frame, "body") then
			n = n + 1
			if n == index then return frame end
		end
	end
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "hover-delete-" .. client,
	fixed = { client = client },
	dims = { { "group", { "first", "last" } }, { "typed", { "no", "same", "new", "empty" } }, { "leave", { "delete", "enter" } } },
	cell = function(c)
		db.hoverGroups = Copy(start)
		ns.BumpSettings()
		P.Layout()
		local at = c.group == "first" and 1 or #start
		for _, card in ipairs(P.cards or {}) do for _, line in ipairs(card.lines or {}) do if line.sub or line.body then pcall(P.Open, line, true) end end end
		local line = LineOf(at)
		if not line then return "no line" end
		local box, focused, text = line.name, false, start[at].name
		box.SetText = function(_, t) text = tostring(t) end
		box.GetText = function() return text end
		box.HasFocus = function() return focused end
		box.ClearFocus = function(self)
			if not focused then return end
			focused = false
			self:GetScript("OnEditFocusLost")(self)
		end
		if c.typed ~= "no" then
			focused = true
			text = ({ same = start[at].name, new = "Half typed", empty = "" })[c.typed]
		end
		if c.leave == "enter" then
			box:ClearFocus()
			local now = Names()
			return ("%d groups, named %s"):format(#now, now[at] == "Half typed" and "as typed" or now[at] == start[at].name and "as before" or now[at])
		end
		line.delete:GetScript("OnClick")(line.delete)
		box:ClearFocus() -- (the page laid out again hides the box: the game lets it go then)
		local now, wrong = Names(), 0
		local n = 0
		for i, group in ipairs(start) do
			if i ~= at then
				n = n + 1
				if now[n] ~= group.name then wrong = wrong + 1 end
			end
		end
		return ("%s, %s"):format(#now == #start - 1 and "one gone" or #now .. " left", wrong == 0 and "the others as named" or wrong .. " renamed")
	end,
	expect = function(c)
		if c.leave == "enter" then return ("%d groups, named %s"):format(#start, c.typed == "new" and "as typed" or "as before") end
		return "one gone, the others as named"
	end,
})

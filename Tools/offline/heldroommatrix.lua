-- A Style page's length while its preview is held at the top (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-held-preview-length.md):
--   python -I Tools/offline/run.py Tools/offline/heldroommatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/heldroommatrix.lua --base <ref>
-- StylePages.lua's own Lift, SetRoom and Drop (found through their callers'
-- upvalues), on stand-in frames: a page 1000 long, its preview's spot 244,
-- lifted and held (its room on the page 60). Then the page's length changes
-- while it's held (a part card picked, a Smart drawer opened: the Studio
-- refits its content) by none, +300 or -200, and the next thing is a scroll
-- step (the room set again) or the drop (the preview back in its spot).
-- Each cell: the page's length after it. The rule: the page keeps the length
-- its own content gives it, less the room the held preview took away; back
-- in its spot, all of its room again.
-- (02a0071f set the length from the length at the lift: a change while held
-- was undone at the next scroll, rows cut off or empty space at the bottom.)

local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
-- (The stand-in's frames are 20 high whatever is set: heights and the scroll
-- child kept here.)
local GetHeight, SetHeight = wow.Methods.GetHeight, wow.Methods.SetHeight
wow.Methods.SetHeight = function(self, h) self._h = h if SetHeight then return SetHeight(self, h) end end
wow.Methods.GetHeight = function(self) return self._h or GetHeight(self) end
wow.Methods.SetScrollChild = function(self, child) self._child = child end
wow.Methods.GetScrollChild = function(self) return self._child end

-- StylePages.lua's locals, through the upvalues of the ns functions there.
local found = {}
local function Walk(fn, depth, seen)
	if depth > 10 or seen[fn] then return end
	seen[fn] = true
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if type(value) == "function" then
			local source = debug.getinfo(value, "S").source
			if source:find("StylePages.lua", 1, true) and (name == "Lift" or name == "Drop" or name == "SetRoom") then
				found[name] = found[name] or value
			end
			Walk(value, depth + 1, seen)
		end
	end
end
local seen = {}
for _, value in pairs(ns) do
	if type(value) == "function" and debug.getinfo(value, "S").source:find("StylePages.lua", 1, true) then
		Walk(value, 0, seen)
	end
end
assert(found.Lift and found.Drop and found.SetRoom, "StylePages.lua's Lift, Drop and SetRoom not found")

local DELTA = { none = 0, longer = 300, shorter = -200 }
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "held-room",
	fixed = { client = client },
	dims = {
		{ "change", { "none", "longer", "shorter" } },
		{ "next", { "scroll", "drop" } },
	},
	cell = function(c)
		local scroll = CreateFrame("ScrollFrame", nil, UIParent)
		local child = CreateFrame("Frame", nil, scroll)
		scroll:SetScrollChild(child)
		child:SetHeight(1000)
		local spot = CreateFrame("Frame", nil, child)
		spot:SetHeight(244)
		local preview = CreateFrame("Frame", nil, child)
		preview:SetHeight(244)
		preview.stackSpot = spot
		local hub = CreateFrame("Frame", nil, UIParent)
		local pin = { scroll = scroll, hub = hub, home = child }
		found.Lift(preview, pin)
		found.SetRoom(pin, spot, 60)
		child:SetHeight(child:GetHeight() + DELTA[c.change])
		if c.next == "scroll" then found.SetRoom(pin, spot, 60) else found.Drop(preview, pin) end
		return tostring(math.floor(child:GetHeight() + 0.5))
	end,
	pins = {
		{ "change=none next=scroll", "816" },
		{ "change=none next=drop", "1000" },
		{ "change=longer next=scroll", "1116" },
		{ "change=longer next=drop", "1300" },
		{ "change=shorter next=scroll", "616" },
		{ "change=shorter next=drop", "800" },
	},
})

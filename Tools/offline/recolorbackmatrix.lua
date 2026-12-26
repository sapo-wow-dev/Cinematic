-- Interface Recolor put back: the game's own color under the tint (the audit kit's matrix; card
-- Tools/audits/2026-12-26-recolor-put-back.md):
--   python -I Tools/audit.py diff "Tools/offline/recolorbackmatrix.lua forever" "Tools/offline/recolorbackmatrix.lua retail" --base <ref>
-- had: the texture's color before the tint. during: what the game does to it while it's tinted. twice: tinted in a
-- second theme's color before it's put back. Each cell: tinted / put back.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local SECRET = {}
hooksecurefunc = function() end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	hooksecurefunc = function(target, name, post)
		if type(target) ~= "table" then return end
		local old = target[name]
		if type(old) ~= "function" then return end
		rawset(target, name, function(...) old(...) post(...) end)
	end
end)
issecretvalue = function(v) return v == SECRET end
local function Up(fn, wanted, depth)
	for i = 1, 120 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == wanted then return value end
		if type(value) == "function" and (depth or 0) < 5 then
			local found = Up(value, wanted, (depth or 0) + 1)
			if found then return found end
		end
	end
end
local Tint = assert(Up(ns.RefreshInterfaceRecolor, "Tint"), "no Tint")
local function Texture(r, g, b, grey)
	local t = { c = { r, g, b, 0.5 }, grey = grey }
	function t:GetVertexColor() return self.c[1], self.c[2], self.c[3], self.c[4] end
	function t:SetVertexColor(...) self.c = { ... } self.c[4] = self.c[4] or 1 end
	function t:IsDesaturated() return self.grey end
	function t:SetDesaturated(on) self.grey = on end
	function t:Say()
		local c = self.c
		if c[1] == SECRET then return "secret" end
		return ("%g,%g,%g%s"):format(c[1], c[2], c[3], self.grey and ",grey" or "") .. "@" .. tostring(c[4])
	end
	return t
end
local HAD = { white = { 1, 1, 1, false }, gold = { 1, 0.8, 0, false }, grey = { 0.5, 0.5, 0.5, true }, secret = { SECRET, SECRET, SECRET, false } }
local WAS = { white = "1,1,1@0.5", gold = "1,0.8,0@0.5", grey = "0.5,0.5,0.5,grey@0.5", secret = "1,1,1@0.5" }
dofile("Tools/offline/matrix.lua").Run({
	name = "recolor-put-back",
	fixed = { client = client },
	dims = { { "had", { "white", "gold", "grey", "secret" } }, { "during", { "nothing", "red", "greyed" } }, { "twice", { "no", "yes" } } },
	cell = function(c)
		local t = Texture(unpack(HAD[c.had]))
		Tint(t, { 0.1, 0.2, 0.3 }, "x")
		if c.twice == "yes" then Tint(t, { 0.4, 0.5, 0.6 }, "x") end
		if c.during == "red" then t:SetVertexColor(1, 0, 0, 0.5) elseif c.during == "greyed" then t:SetDesaturated(true) end
		local tinted = t:Say()
		Tint(t, nil)
		return tinted .. " / " .. t:Say()
	end,
	expect = function(c)
		local tinted = c.twice == "yes" and "0.4,0.5,0.6,grey@0.5" or "0.1,0.2,0.3,grey@0.5"
		local back = c.during == "red" and (c.had == "grey" and "1,0,0,grey@0.5" or "1,0,0@0.5") or WAS[c.had]
		if c.during == "greyed" and c.had ~= "grey" then back = back:gsub("@", ",grey@") end
		return tinted .. " / " .. back
	end,
})

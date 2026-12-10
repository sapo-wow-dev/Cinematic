-- The gamepad menu's window closes with its owner, its loop under the addon's error net
-- (Skin.lua: the pad menu window's OnUpdate, ns.SetOnUpdate; the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-pad-menu-loop.md):
--   python -I Tools/offline/run.py Tools/offline/padmenuloopmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/padmenuloopmatrix.lua forever --base <ref>
-- With WoW Forever's gamepad UI on, our menus open in our own window (1be1eda2). While
-- open, a loop closes it once the frame that opened it is hidden. The owner shown,
-- hidden, or one whose IsVisible errors (another addon's frame gone wrong); two
-- frames pass. Each cell: the window open or closed, and whether an error got out of
-- the loop to the game. What's right: closed with its owner gone, open with it shown,
-- and no error out of the loop (the addon's net catches and logs it: ns.SetOnUpdate).
-- Checkup 2026-12-10: the loop was a raw SetScript("OnUpdate").
-- luacheck: push ignore 111 112 113 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
ns.padMenuForce = true
local function Generator(_, root)
	root:CreateButton("A", function() end)
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "pad-menu-loop",
	fixed = { client = client },
	dims = {
		{ "owner", { "shown", "hidden", "broken" } },
	},
	cell = function(c)
		local owner = CreateFrame("Button", nil, UIParent)
		owner:Show()
		local win = ns.ContextMenu(owner, Generator)
		if c.owner == "hidden" then owner:Hide() end
		if c.owner == "broken" then owner.IsVisible = function() error("another addon's frame broke") end end
		local escaped = false
		for _ = 1, 2 do
			local loop = win:GetScript("OnUpdate")
			if loop and not pcall(loop, win, 0.016) then escaped = true end
		end
		local out = (win:IsShown() and "open" or "closed") .. (escaped and ", an error out" or "")
		win:Hide()
		return out
	end,
	pins = {
		{ "owner=shown", "open" },
		{ "owner=hidden", "closed" },
		{ "owner=broken", "open" },
	},
})
-- luacheck: pop

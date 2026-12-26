-- The dev copy's Addon Support Tools page (the Dev hub): the older parts of the Addons page (All frames, Scan frames,
-- Support files, Custom Support, Links, Conflicts), the Support Lab's switch, and Check all. It was a card under the
-- Addons list; the card is UI/AddonsPage.lua's AP.BuildTools. A part opened from here has "< Dev tools" to come back.
-- Only in CinematicDev.toc. Cost: closed, nothing runs; open, a few rows (Check all's line pulses while it runs).
local _, ns = ...

-- The Dev hub's other pages, first in the list: it is their way in, the path at the top opens no list of pages since
-- 2026-12-26. A new Dev page goes here too (Tools/offline/themestwo.lua: every page of the hub has its line).
ns.DEV_PAGES = { "Themes 2.0", "Held Game Settings", "Plate Switches", "Name Sizing", "Demo Commands", "Minimap Copy",
	"Module Editor", "Camera Settings" }

function ns.CreateAddonToolsPage(kit)
	local canvas, content = kit.CreateScrollPage(true)
	local title = kit.Label(content, "GameFontNormalLarge", "Addon Support Tools")
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, "The Addons page's older parts, and the Support Lab: Lab turns it on, "
		.. "and with it on and a supported addon loaded, Check all learns every one again and compares it with our hand-written support.")
	local function MakeBody()
		local first = {}
		for _, name in ipairs(ns.DEV_PAGES) do
			-- (Only what this client makes: Name Sizing is Forever's.)
			if ns.PageCanvas(name) then
				first[#first + 1] = { key = name, label = name, go = function() ns.OpenOptions(name) end }
			end
		end
		local tools = ns.AddonsPage.BuildTools(content, 560, first)
		tools:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -12)
		-- (Set, not hooked: the first show runs the OnShow the body set; the canvas has no other.)
		canvas:SetScript("OnShow", function()
			tools.Refresh()
			kit.FitContentHeight(content)
		end)
	end
	ns.LazyPageBody(canvas, "Addon Support Tools", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Addon Support Tools", "Addon Support Tools")
end

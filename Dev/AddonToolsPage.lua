-- The dev copy's Addon Support Tools page (the Dev hub): the older parts of the Addons page (All frames, Scan frames,
-- Support files, Custom Support, Links, Conflicts), the Support Lab's switch, and Check all. It was a card under the
-- Addons list; the card is UI/AddonsPage.lua's AP.BuildTools. A part opened from here has "< Dev tools" to come back.
-- Only in CinematicDev.toc. Cost: closed, nothing runs; open, a few rows (Check all's line pulses while it runs).
local _, ns = ...

function ns.CreateAddonToolsPage(kit)
	local canvas, content = kit.CreateScrollPage(true)
	local title = kit.Label(content, "GameFontNormalLarge", "Addon Support Tools")
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, "The Addons page's older parts, and the Support Lab: Lab turns it on, "
		.. "and with it on and a supported addon loaded, Check all learns every one again and compares it with our hand-written support.")
	local function MakeBody()
		local tools = ns.AddonsPage.BuildTools(content, 560)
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

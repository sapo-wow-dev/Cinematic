-- The CineMode page's banner tooltip (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/bannertip.lua <forever|retail>
-- Error tooltip-settext-empty-fontstring (Tools/errors/known.lua): hovering
-- the banner right after the page was first made gave
-- "Options.lua:5408: bad argument #1 to 'SetText'". The page is made while
-- shown, so the banner's OnShow (its first paint) didn't run, its title was
-- still empty, and the tooltip read it back: GetText() is nil on an empty
-- font string. The stand-in's Show runs no scripts either, as that first
-- show. Says PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client)
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- (The game's SetText refuses nil: as the error said.)
local texts = {}
rawset(GameTooltip, "SetText", function(_, text)
	if type(text) ~= "string" and type(text) ~= "number" then
		error("bad argument #1 to 'SetText' (Usage: self:SetText(text [, color, alpha, wrap]))", 2)
	end
	texts[#texts + 1] = text
end)

ns.MakeLazyPages("bannertip test", { { canvas = ns.settingsCanvases.CineMode } })

-- (The banner: the Button with a title and an icon, its big switch inside.
-- Its short line went in 5fecaa66, 2026-12-06: the top row's one line.)
local banner
for _, frame in ipairs(wow.frames) do
	if frame._kind == "Button" and frame.title and frame.icon and frame.searchSkip then banner = frame end
end
Check(banner ~= nil, "the CineMode page's banner is made")
if banner then
	Check(banner.title:GetText() ~= nil, "its title has words as it's made, before any show ("
		.. tostring(banner.title:GetText()) .. ")")
	for _, on in ipairs({ true, false }) do
		ns.lastCinematic = on
		banner.title._text = nil -- (as before the first paint: the tooltip mustn't read it back)
		local ok, err = pcall(banner:GetScript("OnEnter"), banner)
		Check(ok and texts[#texts] == (on and ns.L["CineMode is on"] or ns.L["CineMode is off"]),
			"hovered with CineMode " .. (on and "on" or "off") .. ": the tooltip's title is "
			.. tostring(ok and texts[#texts] or err))
	end
end

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)

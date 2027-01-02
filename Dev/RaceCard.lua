-- The Style page's Race card, after Class (the user, 2027-01-02: "a dev only section here for race"), and the races' frames. Dev copy only
-- (CinematicDev.toc, its pictures in .pkgmeta). The first is the Orc: your own frame; the target, the minimap and the rest stay the game's till
-- there's art for them. A click puts it on, The game's look under it as Class has it; a click again takes it off.
-- It goes on as a look of Themes 2.0 does (ThemesTwo.lua: CinematicDB.devThemesTwo), so it's back at login and off as another set is picked.
-- The card's picture is the game's own crest from the player's files, by path; none of it is in the addon.
-- Cost: one card's frame as the Style page is first drawn; the Orc's frame as it's first put on, then what a class's costs. Off: nothing.
local _, ns = ...
ns.Module("style", function()
-- (The numbers: Media/make_orc_art.py prints them; what each is: ClassFrames.lua, over WARRIOR. rim: how far the art goes under the power bar.)
local ORC = {
	key = "orc", art = { -5.41, -15.72, 236.5, 128.51 }, holes = "OrcHoles", rim = 4.5,
	pictures = { { 256, "OrcFrameSmall", "Small" }, { 0, "OrcFrameTiny", "Tiny" } },
	face = 27.6, health = { 90, 33.84, 120.27, 19.42 }, power = { 87.36, 54.82, 122.91, 10.1 },
	name = { 152.9, 27.3, 104 }, level = { 28.9, 74 }, tile = { scale = 0.82, x = -5, y = -18 },
}
if not ns.MakeClassFrame then return end
ns.RACE_FRAMES = { orc = ns.MakeClassFrame(ORC) }
ns.CLASS_FRAMES.orc = ns.RACE_FRAMES.orc -- (worn and taken off as theirs)

local S, Set = ns.stylePage and ns.stylePage.sets, ns.ClassSet
if not S then return end -- (a client with no sets)
local CREST, SIZE, TOP = "Interface\\Glues\\CREDITS\\Orcshield", 70, -2 -- (four tiles of 256, two by two)
table.insert(S.order, 3, "race")

local function Make(card)
	card.sample = CreateFrame("Frame", nil, card)
	card.sample:SetSize(SIZE, SIZE)
	card.sample:SetPoint("TOP", 0, TOP)
	card.sample:EnableMouse(false)
	for i = 1, 4 do
		local tile = card.sample:CreateTexture(nil, "ARTWORK")
		tile:SetTexture(CREST .. i)
		tile:SetSize(SIZE / 2, SIZE / 2)
		tile:SetPoint("TOPLEFT", (i - 1) % 2 * SIZE / 2, -math.floor((i - 1) / 2) * SIZE / 2)
	end
	-- (A dev-only part's red X, as the hubs' icons have it.)
	for _, x in ipairs({ -22, -10 }) do
		local line = card.over:CreateLine(nil, "OVERLAY")
		line:SetThickness(3)
		line:SetColorTexture(1, 0.15, 0.15, 0.9)
		line:SetStartPoint("TOPRIGHT", card.over, x, -10)
		line:SetEndPoint("TOPRIGHT", card.over, -32 - x, -22)
	end
	card.more:SetText("")
	card:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Race", 1, 0.82, 0)
		GameTooltip:AddLine("(dev only)", 1, 0.25, 0.25)
		GameTooltip:AddLine("Your own frame", 1, 1, 1)
		GameTooltip:Show()
	end)
	card:HookScript("OnLeave", function() GameTooltip:Hide() end)
end
local Race = {
	wide = 92, -- (its round crest needs no more: the other three keep their words whole)
	On = function() return ns.ThemesTwoSaved().theme == "orc" end,
	Draw = function(card)
		if not card.sample then Make(card) end
		card:Say("Race", "Orc")
	end,
}
function Race.Use()
	if not ns.StyleThemeOutOfFights() then return end
	if Race.On() then
		Set.ClearDev()
		ns.ApplyClassSet(true)
	else
		if Set.Now() ~= "game" then S.Use("game") end -- (Class's or Basic's own look off first: one Undo)
		ns.ThemesTwoSaved().theme = "orc"
		ns.ApplyClassSet(true)
	end
	S.DrawCards()
end
S.own.race = Race
end) -- (ns.Module "style")

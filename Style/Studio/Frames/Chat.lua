-- Style Studio frame: Chat (the Chat Style page, Style/ChatPage.lua; what's drawn, Style/ChatStyle.lua).
local _, ns = ...
ns.Module("style", function()
if not ns.MakeChatSample then return end
local L = ns.L
local R = ns.Studio.R

ns.StyleFrame("chat", {
	label = L["Chat"], band = "Interface", sub = "Info", subRank = 6, page = "Chat Style", switch = "chatStyle",
	refresh = function() if ns.RefreshChatStyle then ns.RefreshChatStyle() end end,
	preview = function(parent, width)
		local holder = CreateFrame("Frame", nil, parent)
		holder:SetSize(width, 200)
		local sample = ns.MakeChatSample(holder)
		sample:SetPoint("CENTER", 0, -12)
		function holder:Refresh()
			ns.StyleScene(self, 0.5, 0.85)
			sample:Dress()
		end
		holder:SetScript("OnShow", holder.Refresh)
		return holder
	end,
	parts = {
		{ id = "window", label = L["Window"], groups = {
			R.Group("Text",
				R.Choice("chatLookNames", L["Channel names"], { { "full", L["Full"] }, { "name", L["Name"] }, { "letter", L["Letter"] },
					{ "number", L["Number"] }, { "none", L["None"] } })),
			R.Group("Background",
				R.Choice("chatLookBack", L["Background"], { { "game", L["The game's"] }, { "soft", L["Soft"] }, { "round", L["Rounded"] },
					{ "none", L["None"] } }),
				R.Choice("chatLookTabs", L["Tabs"], { { "game", L["The game's"] }, { "plain", L["Plain"] } })),
		} },
		{ id = "words", label = L["Words"], groups = {
			R.Group("Text", R.Font("chatLookFont"), R.Outline("chatLookOutline"), R.Shadow("chatLookShadow", { game = false })),
		} },
	},
})
end) -- (ns.Module "style")

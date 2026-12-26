-- The Text on You page in the player copy (phase 6, Tools/self-text-page-plan.md),
-- offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/selftextrelease.lua forever < /dev/null
--   python -I Tools/offline/run.py Tools/offline/selftextrelease.lua retail < /dev/null
-- With Cinematic.toc (no dev files): on WoW Forever the page is built and
-- every setting on it has a /cine find id (its sliders, tiles and segments
-- had none), each kind of text has a line with a switch, and the Shoulder Cam's Follow HUD drops its Floating combat
-- text row for Text on You's (2026-12-13; Style left out: no row); on retail no page, no ids,
-- and the row stays. Says PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local ids = {}
for _, line in ipairs(ns.SettingIds()) do
	local id, page = line:match("^(.-) | (.-) | ")
	if id then ids[id] = page end
end
local KEYS = { "selfTextStyle", "selfTextBy", "selfTextFollow", "selfTextSide", "selfTextMotion", "selfTextHeight",
	"selfTextAcross", "selfTextSize", "selfTextCrit", "selfTextLife", "selfTextFade", "selfTextShadow", "selfTextFont",
	"selfTextEdge", "selfTextMerge", "selfTextMost", "selfTextSticky", "selfText_damageColor", "selfText_healColor" }
local shown = ns.ShoulderFollowRowShown
Check("the Follow HUD's row test is there", type(shown) == "function")
if client == "retail" then
	local any
	for _, key in ipairs(KEYS) do if ids[key] then any = key end end
	Check("no Text on You ids (no page)", any == nil, any)
	Check("Follow HUD keeps Floating combat text", shown and shown("shoulderCamFollowCombatText") == true)
	Check("Follow HUD has no Text on You row", shown and shown("shoulderCamFollowSelfText") == false)
else
	local missing = {}
	for _, key in ipairs(KEYS) do if not ids[key] then missing[#missing + 1] = key end end
	Check("every setting has a find id", #missing == 0, table.concat(missing, ", "))
	-- (2026-12-26: a kind's Show is its line's switch since 33ebabf1, under the picture or its + More, with an id only once
	-- its line is drawn; was selfText_damageShow and selfText_healShow among the ids above.)
	local P = ns.selfTextMenu
	ns.db.selfTextStyle, ns.db.styleGeneral = true, true
	ns.OpenOptions(P.PAGE)
	P.under.IsVisible = function() return true end -- (nothing is, on the stand-in: the page draws only while seen)
	local gameTick = ns.SelfTextGameTick
	ns.SelfTextGameTick = function() return "on" end -- (each kind on in the game's own options: one off there has no switch)
	local function Click(button) button:GetScript("OnClick")(button) end
	local lost, seen = {}, {}
	local function Walk(frame, visit)
		for _, child in ipairs({ frame:GetChildren() }) do
			if child:IsShown() then
				visit(child)
				Walk(child, visit)
			end
		end
	end
	for _, view in ipairs({ "home", "kinds" }) do
		P.Home()
		if view ~= "home" then P.Open(view) end
		Walk(P.under, function(line)
			local key = rawget(line, "item") and line.settingKey
			if key and line.switch and not seen[key] then
				Click(line.switch)
				local off = ns.db[key] == false
				Click(line.switch)
				seen[key] = off and ns.db[key] ~= false
			end
		end)
	end
	ns.SelfTextGameTick = gameTick
	for _, group in ipairs(ns.SELF_TEXT_GROUPS) do
		if not seen["selfText_" .. group.id .. "Show"] then lost[#lost + 1] = group.id end
	end
	Check("every kind has a line whose switch turns it off and on", #lost == 0 and #ns.SELF_TEXT_GROUPS > 5, table.concat(lost, ", "))
	Check("they're on the Text on You page", ids.selfTextBy and ids.selfTextBy == ids.selfTextStyle, ids.selfTextBy)
	Check("Follow HUD drops Floating combat text", shown and shown("shoulderCamFollowCombatText") == false)
	Check("Follow HUD has Text on You's row", shown and shown("shoulderCamFollowSelfText") == true)
	local loaded = ns.ModuleLoaded
	ns.ModuleLoaded = function(name) return name ~= "style" and loaded(name) end
	Check("not with Style left out", shown and shown("shoulderCamFollowSelfText") == false)
	ns.ModuleLoaded = loaded
	Check("Follow HUD keeps its other rows", shown and shown("shoulderCamFollowCast") == true)
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end

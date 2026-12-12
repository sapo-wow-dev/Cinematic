-- The Triggers page's Timing tab says its numbers are seconds (dev tool, offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/triggerseconds.lua [forever|retail] [lang] < /dev/null
-- A player asked if Go AFK's "Wait before starting" was minutes, seconds or milliseconds
-- (2026-12-12): "sec" showed on your own triggers' lines only. Opened on the Menu Lab's window
-- (menu_dump.lua), one of ours (Go AFK) then one of yours: "sec" after the wait and the
-- cooldown on both, after "Keep going at least" on yours only; none after the chance; and
-- nothing on those two lines cut off or touching what's beside it. PASS or FAIL per check.
local client, lang = arg and arg[1] or "forever", arg and arg[2] or "enUS"
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- (The Menu Lab keeps its addon table and layout to itself: kept as it loads them.)
local ns, F
local realDofile = dofile
dofile = function(path) -- luacheck: ignore 121
	local made = realDofile(path)
	if path:find("style%-lab/frames.lua$") then F = made end
	if path:find("offline/load.lua$") then
		return function(...)
			local a, b = made(...)
			ns = a
			return a, b
		end
	end
	return made
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, "Tools/style-lab/out/triggerseconds.json",
	"only=trigger settings,lang=" .. lang)
dofile = realDofile -- luacheck: ignore 121
local L = ns.L

-- The shown line whose name is label: its texts and boxes, left to right.
local function LineOf(label)
	local found
	local function Walk(frame)
		if found or rawget(frame, "_shown") == false then return end
		local name = rawget(frame, "label")
		if type(name) == "table" and rawget(name, "_text") == label and frame:IsVisible() then found = frame return end
		for _, child in ipairs(frame._children or {}) do Walk(child) end
	end
	Walk(SettingsPanel)
	if not found then return nil end
	local parts = {}
	for _, region in ipairs(found._regions or {}) do
		local text = rawget(region, "_text")
		if type(text) == "string" and text ~= "" and rawget(region, "_shown") ~= false then
			local left = F.Rect(region)
			parts[#parts + 1] = { text = text, left = left, right = left + region:GetStringWidth(),
				cut = region:IsTruncated() }
		end
	end
	for _, child in ipairs(found._children or {}) do
		if child._kind == "EditBox" and rawget(child, "_shown") ~= false then
			local left, _, width = F.Rect(child)
			parts[#parts + 1] = { text = "[box]", left = left, right = left + width }
		end
	end
	table.sort(parts, function(a, b) return a.left < b.left end)
	return parts
end
local function Line(who, label, want)
	local parts = LineOf(label)
	if not parts then return Check(false, who .. ": no line " .. label) end
	local words, clear = {}, true
	for i, part in ipairs(parts) do
		words[i] = part.text
		if part.cut or (i > 1 and part.left < parts[i - 1].right + 2) then clear = false end
	end
	local got = table.concat(words, " ")
	Check(got == want, ("%s: %s (want %s)"):format(who, got, want))
	Check(clear, ("%s, %s: nothing cut or touching"):format(who, label))
end
local function Timing(id)
	ns.OpenTriggerPage(id)
	for _, page in ipairs(ns.SettingsPages()) do
		if page.canvas and page.canvas:IsVisible() then
			for _, set in ipairs(ns.PageTabSets(page.canvas.content or page.canvas)) do
				for _, tab in ipairs(set) do
					local label = tab.label or tab
					if label.GetText and label:GetText() == L["Timing"] then tab:Click() return end
				end
			end
		end
	end
	Check(false, "no Timing tab for " .. id)
end

local wait, cooldown, sec = L["Wait before starting"], L["Cooldown"], L["sec"]
local chance = L["Chance (%)"]
Timing("b:AFK")
Line("Go AFK", wait, ("%s [box] %s"):format(wait, sec))
Line("Go AFK", cooldown, ("%s [box] %s %s [box]"):format(cooldown, sec, chance))
local mine = ns.AddLibTrigger("emote:cheer", {})
Timing(mine)
Line("yours", wait, ("%s [box] %s %s [box] %s"):format(wait, sec, L["Keep going at least"], sec))
Line("yours", cooldown, ("%s [box] %s %s [box]"):format(cooldown, sec, chance))
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end

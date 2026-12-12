-- The recorder's game settings (Tools/sim-plan.md part 1): every setting
-- Cinematic changes (ns.cvarSets, registered with ns.CVarSet), per client,
-- each at the value the recorder holds while recording. Loads Cinematic on
-- the stand-in (Tools/offline/load.lua) and writes
-- Tools/sim/recorder/CVars.lua. From the repo root:
--   python -I Tools/offline/run.py Tools/sim/cvars.lua           (writes it)
--   python -I Tools/offline/run.py Tools/sim/cvars.lua --check   (fails if it's stale or a set has no mark)
--
-- A setting two sets want differently takes the side that makes the game
-- send more (plates on, soft targeting on, the larger range): a recording
-- with more can be cut down in the replay, one with less can't be filled in.
-- Where that doesn't say, the value most sets want; a tie fails the check
-- until someone decides (PICK below).
-- Each set carries a mark: what it does to what the game sends, from the
-- engine rules (simprobe run 1, Forever, 2026-11-30). A set with no mark fails
-- the check, so a new one can't slip in unweighed.
-- luacheck: push ignore 111 112 113 212
local CLIENTS = { "forever", "retail", "classic_era" }

-- What each set does to what the game sends.
--   more:     sends more with it on (rules forever.plate.settings-events-sent,
--             forever.softtarget.interact-events-sent)
--   nothing:  tested, no steady change (rules forever.camera.settings-send-nothing,
--             forever.plate.settings-events-sent)
--   untested: not weighed yet (already at its values in run 1)
--   unclear:  weighed, too noisy to say: the fight sets (simprobe run 2: each
--             fight sends differently); held at the side that would send more
local MARKS = {
	["Duel plates"] = "more",
	["Friendly player plates on"] = "more",
	["Quest soft targeting"] = "more",
	["Fishing reel"] = "more",
	["Plates off"] = "nothing",
	["All plates on"] = "nothing",
	["Enemy plates on"] = "nothing", -- (the same enemy settings as All plates on)
	["Plates one size"] = "nothing",
	["Offscreen plates on"] = "nothing",
	["Offscreen plates off"] = "nothing",
	["Class color names"] = "nothing",
	["Nameplate style"] = "nothing",
	["Instance plates off: Friends"] = "nothing",
	["Instance plates off: FriendlyMinions"] = "nothing",
	["Instance plates off: FriendlyNPCs"] = "nothing",
	["Cursor Hide: software cursor"] = "nothing",
	["Max zoom raised"] = "nothing",
	["Recenter"] = "nothing",
	["Game's low health flash off"] = "nothing",
	["Heavier weather"] = "nothing",
	["Friendly player bars on"] = "untested",
	["Friendly minion plates on"] = "untested",
	["Object icons hidden"] = "untested",
	["Combat text off"] = "unclear",
	["Target circle off"] = "untested",
	["Self highlight off"] = "untested",
	["Floating combat text on"] = "untested",
}
-- (Families named by a pattern: the per-kind sets.)
local MARK_PATTERNS = {
	{ "^Names: ", "nothing" },
	{ "^Follow off: ", "nothing" },
	{ "^Game's .* numbers o[nf]f?$", "unclear" },
	{ "^Raid ", "untested" },
}
local function MarkOf(label)
	if MARKS[label] then return MARKS[label] end
	for _, p in ipairs(MARK_PATTERNS) do
		if label:find(p[1]) then return p[2] end
	end
end

-- Settings where the side that sends more is known: the larger number
-- (on over off, 3 over 1 for soft interact, the longer range).
local MORE_IS_LARGER = {
	"^nameplateshow", "^unitname", "^softtargetinteract", "^softtargeticon", "^softtargetnameplate",
	"^nameplategameobjectmaxdistance", "^enablefloatingcombattext", "^floatingcombattext", "^findyourself",
	"^objectselectioncircle",
}
-- A decision by hand where neither rule says (setting, lower-cased -> value).
local PICK = {
	camerasmoothstyle = "0", -- (Follow off x7 want 0, Recenter 2: sends nothing either way; most sets' value)
}

local function Larger(name)
	local low = name:lower()
	for _, p in ipairs(MORE_IS_LARGER) do
		if low:find(p) then return true end
	end
	return false
end

-- { { name, value, sets = "a, b", marks = "more", why = "..." }, ... }, problems
local function Build(client)
	local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
	local byName, order, problems = {}, {}, {}
	for _, set in ipairs(ns.cvarSets or {}) do
		local label = tostring(set.label)
		local mark = MarkOf(label)
		if not mark then problems[#problems + 1] = ("%s: set %q has no mark (MARKS in Tools/sim/cvars.lua)"):format(client, label) end
		for name, value in pairs(set.values or {}) do
			local key = name:lower()
			local entry = byName[key]
			if not entry then
				entry = { name = name, wants = {}, sets = {}, marks = {} }
				byName[key] = entry
				order[#order + 1] = key
			end
			value = tostring(value)
			entry.wants[value] = (entry.wants[value] or 0) + 1
			entry.sets[#entry.sets + 1] = label
			entry.marks[mark or "?"] = true
		end
	end
	table.sort(order)
	local list = {}
	for _, key in ipairs(order) do
		local e = byName[key]
		local values = {}
		for v in pairs(e.wants) do values[#values + 1] = v end
		table.sort(values)
		local value, why
		if #values == 1 then
			value, why = values[1], "the only value"
		elseif PICK[key] then
			value, why = PICK[key], "picked by hand (PICK)"
		elseif Larger(e.name) and tonumber(values[1]) then
			value = values[1]
			for _, v in ipairs(values) do
				if (tonumber(v) or -math.huge) > tonumber(value) then value = v end
			end
			why = "sends more (the larger of " .. table.concat(values, ", ") .. ")"
		else
			local best, n, tie = nil, -1, false
			for _, v in ipairs(values) do
				if e.wants[v] > n then best, n, tie = v, e.wants[v], false
				elseif e.wants[v] == n then tie = true end
			end
			if tie then
				problems[#problems + 1] = ("%s: %s is wanted %s by different sets and nothing decides: add it to PICK")
					:format(client, e.name, table.concat(values, " / "))
			end
			value, why = best, "most sets' value"
		end
		local marks = {}
		for m in pairs(e.marks) do marks[#marks + 1] = m end
		table.sort(marks)
		table.sort(e.sets)
		list[#list + 1] = { name = e.name, value = value, sets = table.concat(e.sets, ", "),
			marks = table.concat(marks, ","), why = why }
	end
	return list, problems
end

local function Quote(s)
	return ("%q"):format(s)
end

local function Render(all)
	local out = {
		"-- The game settings the recorder holds while recording, per client.",
		"-- Made by Tools/sim/cvars.lua from Cinematic's own sets (ns.cvarSets). Don't edit.",
		"-- marks: more / nothing / untested (what the sets do to what the game sends).",
		"local _, ns = ...",
		"ns.SIM_CVARS = {",
	}
	for _, client in ipairs(CLIENTS) do
		out[#out + 1] = "\t" .. client .. " = {"
		for _, e in ipairs(all[client]) do
			out[#out + 1] = ("\t\t{ name = %s, value = %s, marks = %s, sets = %s },"):format(Quote(e.name), Quote(e.value),
				Quote(e.marks), Quote(e.sets))
		end
		out[#out + 1] = "\t},"
	end
	out[#out + 1] = "}"
	return table.concat(out, "\n") .. "\n"
end

local check = arg and arg[1] == "--check"
local all, problems = {}, {}
for _, client in ipairs(CLIENTS) do
	local list, p = Build(client)
	all[client] = list
	for _, x in ipairs(p) do problems[#problems + 1] = x end
	local counts = {}
	for _, e in ipairs(list) do
		for m in e.marks:gmatch("[^,]+") do counts[m] = (counts[m] or 0) + 1 end
	end
	print(("%s: %d settings (more %d, nothing %d, unclear %d, untested %d)"):format(client, #list, counts.more or 0,
		counts.nothing or 0, counts.unclear or 0, counts.untested or 0))
end
local text = Render(all)
local path = "Tools/sim/recorder/CVars.lua"
if check then
	local f = io.open(path, "r")
	local was = f and f:read("*a") or ""
	if f then f:close() end
	if was:gsub("\r", "") ~= text then problems[#problems + 1] = path .. " is stale: run Tools/sim/cvars.lua" end
else
	local f = assert(io.open(path, "w"))
	f:write(text)
	f:close()
	print("wrote " .. path)
end
for _, p in ipairs(problems) do print("FAIL " .. p) end
if #problems > 0 then os.exit(1) end
print("OK")
-- luacheck: pop

-- Other readers of a frame's name meeting a secret one (the audit kit's matrix; fix card
-- Tools/audits/2026-12-20-secret-other-names.md):
--   python -I Tools/offline/run.py Tools/offline/secretnamesmatrix.lua [forever|retail] < /dev/null
-- site: the frame guesser's look (guess), a frame's owner asked (owner), DBM's bar row (dbm).
-- name: plain, secret, none. A secret name must be skipped with no error.
-- NOT covered here (locals nothing offline reaches): ShoulderCam's aim.OverWorld and RaidStyle's GroupOf.
local client = arg and arg[1] or "forever"
local Secret = dofile("Tools/offline/secretstandin.lua")
local realType = type
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function() Secret.Install() end)
-- luacheck: pop

local dbm
for _, known in ipairs(ns.ADDON_FRAMES) do
	if known.key == "dbmBars" or (known.match and tostring(known.label):find("Boss Mods")) then dbm = dbm or known end
end

local cell = 0
local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "secret-names",
	fixed = { client = client },
	dims = {
		{ "site", { "guess", "owner", "dbm" } },
		{ "name", { "plain", "secret", "none" } },
	},
	cell = function(c)
		cell = cell + 1
		local own = c.name == "plain" and (c.site == "dbm" and "DBT_Bar_1" or "Sm" .. cell) or nil
		local parent = UIParent
		local holder
		if c.site == "dbm" then holder = wow.CreateFrame("Frame", nil, UIParent) parent = holder end
		local frame = wow.CreateFrame("Frame", own, parent)
		frame:SetSize(100, 40)
		frame:SetPoint("CENTER")
		local hidden
		if own then rawset(_G, own, frame) end
		if c.name == "secret" then
			hidden = Secret.New("string")
			rawset(frame, "GetName", function() return hidden end)
			rawset(frame, "GetDebugName", function() return hidden end)
		end
		local ok, result
		if c.site == "guess" then
			ok = pcall(ns.GuessFrames)
			result = "ran"
		elseif c.site == "owner" then
			ok = pcall(ns.FrameOwner, frame)
			result = "ran"
		else
			ok, result = pcall(dbm.match, holder)
			result = result and "match" or "no match"
			holder:SetParent(nil)
		end
		frame:SetParent(nil) -- (so it can't break the cells after it)
		if not ok then return "error" end
		-- (The stand-in can't make a compare or a plain table key fail: whether it was asked is the proof.)
		if hidden and c.site ~= "dbm" then return Secret.asked[hidden] and "checked" or "used unchecked" end
		return result
	end,
	pins = {
		{ "site=guess", "ran" },
		{ "site=owner", "ran" },
		{ "site=dbm", "no match" },
		{ "site=dbm name=plain", "match" },
		{ "site=guess name=secret", "checked" },
		{ "site=owner name=secret", "checked" },
	},
})
type = realType -- luacheck: ignore 121
if os.getenv("MATRIX_NOPINS") ~= "1" and (cells.fails or 0) > 0 then os.exit(1) end

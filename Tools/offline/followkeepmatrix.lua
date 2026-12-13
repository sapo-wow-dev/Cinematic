-- The Follow HUD off to start with, and everyone who has Cinematic keeping theirs, every state (the audit kit's
-- matrix, fix card Tools/audits/2026-12-13-follow-hud-keeps-all.md):
--   python -I Tools/offline/run.py Tools/offline/followkeepmatrix.lua [forever|retail] < /dev/null
-- Where the value is kept x the Shoulder Cam on or off there x Frames follow you as saved (left out: the old
-- default, on). Each cell: whether their frames slide with the Shoulder Cam turned on after the update.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local Matrix = dofile("Tools/offline/matrix.lua")
local ns = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop
local CAM, FRAMES = "shoulderCam", "shoulderCamFrames"
local function Slides(value, base)
	if value == nil then value = base end
	return value and "slide" or "stay put"
end
Matrix.Run({
	name = "follow-keep",
	fixed = { client = client },
	dims = { { "kept", { "live", "other-input", "profile", "reset-point", "backup", "deleted-backup", "old-code" } },
		{ "cam", { "on", "off" } }, { "frames", { "unset", "on", "off" } } },
	cell = function(c)
		local s = { [CAM] = c.cam == "on" }
		if c.frames ~= "unset" then s[FRAMES] = c.frames == "on" end
		if c.kept == "live" then
			ns.FollowHudKeep(s) -- (unset: last here before the setting came)
			return Slides(s[FRAMES], ns.DEFAULTS[FRAMES])
		elseif c.kept == "other-input" then
			local keys = { [FRAMES] = c.frames ~= "off" }
			ns.FollowHudKeep({ [CAM] = s[CAM], [FRAMES] = true, padStash = { gamepad = { keys = keys } } })
			return Slides(keys[FRAMES])
		elseif c.kept == "profile" or c.kept == "reset-point" then
			ns.FollowHudKeep({ [CAM] = true, [FRAMES] = true,
				[c.kept == "profile" and "profiles" or "profileResetPoints"] = { ["A player's own"] = s } })
			return Slides(s[FRAMES], ns.RawProfileBase("A player's own")[FRAMES])
		elseif c.kept == "old-code" then
			local got = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
				defaultsSince = 20261214, settings = s }))
			return Slides(got.settings[FRAMES], ns.DEFAULTS[FRAMES])
		end
		local list = { { time = 1, why = "save", settings = s } }
		ns.FollowHudKeep({ [CAM] = true, [FRAMES] = true, profileBackups = c.kept == "backup" and { A = list } or nil,
			deletedProfiles = c.kept == "deleted-backup" and { { name = "Gone", backups = list } } or nil })
		return Slides(s[FRAMES], ns.DEFAULTS[FRAMES])
	end,
	pins = { { "", "slide" }, { "frames=off", "stay put" } },
})

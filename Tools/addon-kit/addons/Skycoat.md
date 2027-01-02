# Skycoat

Version read: 1.0.5 (forever; latest on CurseForge, uploaded 2026-12-31), 2027-01-02

## What it is
Weather on the game's own frames: snow, ice, rain, sand. It follows the zone's real weather.
- Player, target, action bars, XP bar, minimap, chat windows, quest tracker: a weather panel on each.
- Skycoat_BetterBlizzFrames: the same on BetterBlizzFrames' unit frames. Skycoat_Palettes: the art. Skycoat_Preview: its demo modes.

## How a player starts it
- On by default. First login opens its setup window (SkycoatOnboarding, UI/Onboarding.lua:277);
  `SkycoatDB.effectSetupComplete` says it's done, and the window is never made again.
- `/skycoat` (Core/Skycoat.lua:1085), a minimap button, its page in the game's options.

## What each part needs before it shows
- Any panel: weather (or a test, below), its part on (`SkycoatDB.player`, `.target`, ...), `SkycoatDB.enabled`.
- The player frame (Profiles/Blizzard/ProfilePlayer.lua:110-170): the game's own art, size and crop, no
  mask on it, no vehicle or alternate power art, and **an alpha it can read** (Engine/ProfileGeometry.lua:35:
  secret or nil counts as hidden) (proven qfb10). It binds out of fights only.
- The target frame: the same, and a target.

## Set up for a test
- by code: `SlashCmdList.SKYCOAT("test night snow heavy")` -> snow anywhere, in Tanaris too (Core/Skycoat.lua, command; proven qfb10);
  `SlashCmdList.SKYCOAT("live")` -> the real weather again. `SkycoatWeatherProfiles.Invalidate("player")` ->
  it looks at the player frame again (Core/Skycoat.lua:658).
- by hand: nothing.
- out of reach: its bound frames and weather state (its private table). Its panel is an unnamed child of
  PlayerFrame.PlayerFrameContainer with `ignoreInLayout = true` and shown textures.

## Surprises
- Asked to rebind while the frame's alpha is unreadable it drops its panel with no message (`/skycoat
  doctor player` then says "no matching visible frame").
- Cinematic's own class frames hide the game's player art: no snow there, by its own check.

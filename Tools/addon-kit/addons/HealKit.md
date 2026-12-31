# HealKit

Version read: 1.24.0 (_forever_ only, its toc is 16001), 2026-12-12. Newest on CurseForge (project 1740280, uploaded 2026-12-12). No public source repository found. Code read; what a run proved (q6eb1, q75f2, 2026-12-12) says so.

## What it is
Healing frames for WoW Forever: party, raid and pet frames you cast on by clicking (or with keys while the mouse is on them).
- Party: `HealKitParty` (1x1, on `HealKitAnchor`), holding `HealKitParty1`-`5` (you, party1-4) (Frames.lua:463-473).
- Party pets: `HealKitPets` (1x1), holding `HealKitPet1`-`5` (Frames.lua:477-486).
- Raid: `HealKitRaid` (1x1), holding `HealKitRaid1`-`40` (Frames.lua:488-496).
- Raid pets: `HealKitRaidPets` (1x1), holding `HealKitRaidPet1`-`40` (Frames.lua:498-507).
- Extras, each off by default: your target `HealKitTarget`, its target `HealKitTot`, focus `HealKitFocus`, its target `HealKitFocusTot`, the raid's tanks `HealKitSpot` (Frames.lua:512, TargetOfTarget.lua:91, Focus.lua:77, FocusTarget.lua:85, Spotlight.lua:64).
- Quick Buff: `HealKitBuffButton` on UIParent, a button that casts the next missing buff (BuffHelper.lua:1650).
- Cooldown icons: unnamed frames on UIParent, up to 12, off by default (Cooldowns.lua:41-60).
- Blue low mana glow at the screen's edges: unnamed, on UIParent, off by default (LowMana.lua:31-36).
- Windows: `HealKitConfig`, `HealKitWelcome`, `HealKitLetter`, `HealKitSearchBox`, `HealKitBindingCard` (a tooltip), `HealKitDebugBadge` (only while its debug recorder runs). `HealKitPreview` holds its settings window's stand-ins.

## How a player starts it
- Nothing to do: the frames show at login, yours too when solo. First login shows a small welcome card once (`HealKitDB.welcomed`, Core.lua:618).
- `/healkit` or `/kit` opens its settings; also its minimap button and the addon compartment.
- `/kit toggle` hides or shows the frames (saved per character, `HealKitCharDB.framesHidden`).
- It hides the game's `PartyFrame` and `CompactRaidFrameContainer` by tagging them `alwaysBlocked` with AddRoleset, not by alpha (BlizzardFrames.lua:13-42). Run q6eb1: PartyFrame then reads shown true, visible false, alpha 1, IsRolesetFiltered true. They come back in Edit Mode, with `HealKitDB.keepBlizzard`, or with `HealKitDB.showFrames == "never"`.

## What each part needs before it shows
State drivers show and hide the holders, in fights too (Frames.lua:1361-1390).
- Party: solo or in a party with `showFrames` "always"; only in a group with "group". Hidden in a raid.
- Party pets: that pet exists, `petFrames` "party" or "both".
- Raid: a raid. Raid pets: a raid and `petFrames` "both" (default "party": never shown).
- Target: `targetFrame` "above" or "own", and a target (Frames.lua:400-415).
- Target's target: `totFrame` "beside" or "own", and your target has a target.
- Focus and its target: `focusFrame` / `focusTotFrame` "beside" or "own", and a focus (with a target).
- Spotlight: `spotFrame` "tanks", a raid with a main tank or tank role.
- Quick Buff: `buffHelper` on (default), out of a fight, someone missing a buff you know (BuffHelper.lua:1415-1440).
- Cooldown icons: `HealKitDB.cooldowns` set (nil = off), and a ticked spell cooling down, or `cooldownsShow` "always" (CooldownsTab.lua:25, Cooldowns.lua:428).

## Set up for a test
- by code: `HealKitDB` is its live settings table (Core.lua InitDB: `self.db = db`). Set a value, then `SlashCmdList.HEALKIT("toggle")` twice out of a fight: that lays everything out again and sets the state drivers (Frames.lua:375-408). Prints two chat lines. Proven (q6eb1).
- by code: solo, the party frame (you) is up with `showFrames` "always" (q6eb1).
- by code: target and target's target: `targetFrame = "above"`, `totFrame = "beside"`, then target yourself for the target frame. Yourself as target hides target's target (TargetOfTarget.lua:169).
- by code: cooldown icons: `cooldowns` "frames" (beside its frames) or "own", `cooldownsShow = "always"`; its driver wakes on the next cast, SPELL_UPDATE_COOLDOWN, SPELLS_CHANGED or login (Cooldowns.lua:538-580). One click: cast any spell once (q6eb1: six icons a second later).
- `:Show()` on a holder doesn't last: its state driver hid the raid, target, focus and tank holders again within seconds (q6eb1). To see one, have the real target, focus or raid.
- out of reach: its `HK` table (private); a raid, raid pets and Spotlight (need real people).

## Surprises
- Range fading goes on each frame's inner `content`, never on the frame or its holder (FrameCells.lua cellRange), so a fade of the holder isn't fought. The same for its own Opacity and Fade out of combat (`barOpacity`, `oocFade`); `oocFade` 100 hides the holders out of a fight by state driver.
- Each cell's `center` texture ignores its parents' alpha (FrameCells.lua:644): rez, summon and ready check marks stay at full when the holder is faded.
- The cells are secure buttons and keep the mouse while faded: a click on a faded frame still casts.
- Cooldown icons set their own alpha every frame while up (Cooldowns.lua:420); our fade holds over it (q6eb1). They hang by its party frames but have their own row, so they stay up when only Party frames is hidden.
- The blue glow takes a secret alpha from a mana curve (LowMana.lua:154): its GetAlpha can read secret.
- `autoSelfCast` is set only when the player clicks its "Set to Auto" button (Config.lua:1704).

## 2026-12-17 (v1.26.0, Heal Vision on HealKit)
- Heal Vision now fades HealKit's party/raid cells by health: Addon Conflicts row "healVisionFrames" defaults to Both (Theirs = stands aside, Ours = game's frames only). Proven: rule "health" and the faded shot (q26d0, qfd56). Cell alpha reads secret in game, so tests use the rule plus a shot. The `content` range-fade part is left alone (not proven by value).
- Cooldown icons set their alpha every frame by design. Conflicts.lua let them be after 30 sets a second (3043dcef), showing them at 1.00 while hidden (q26d0, qfd56). The row has `noBackoff` now: all 6 icons at 0.00, no let-be line (q9689).
- Not tested: a real raid, raid pets, other players' frames. "Keep auras shown" can't be honored on cells (auras sit inside the cell).

## 2026-12-31 (v1.34.0, read in its code)
- Missing-buff marks (GameMarks.lua) sit inside its cells' content: they fade with the frames.
- `HealKitCardAnchor`, 1x1, holds its spell tooltip; it draws only a Move bar while its settings are open.

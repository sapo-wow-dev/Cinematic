# ProcDoc

Version read: v4.22.1 (_forever_ only; not installed on retail or the Classic clients here), 2026-12-18. Latest on CurseForge as of the same day (its toc has no GitHub link: checked by web search). Proven by run q40e8 (Forever, 2026-12-18, a mage with 6 procs ticked): the recipe (wizard marked seen, `/procdoc test` kept up) makes it ready; our scan holds every unnamed alert piece, cap and timer/pip child under the row `addon:procDocAlerts`; the row hides, stays hidden and comes back (10 pass, 0 fail); `ProcDocMinimapButton` is faded by the minimap addons row; addon kit diff 0 FAIL. Run qe210 (procdocsupport): `ProcDocAuraContainer` is held by the row and takes our SetAlpha with the combat lockdown on, at the lock and 3 s in (qd7a5 measured before the lock, so it only proved the instant combat starts). Three Cooldown Viewer errors tainted by 'ProcDoc' showed in another test's log (qd7a5, 08:29:05), cause not looked into. The rest of this file is from reading the code. The account has no ProcDoc saved file, so its first-run state on the user's characters is not known.

## What it is
Pulsing proc alerts for Forever: a picture on the middle of the screen when a
class proc is up (ProcDoc.lua:2-3), with these parts:
- the alert pictures (1 or 2 "pieces" a proc, mirrored round the centre), a
  countdown number, a fade line, stack dots, a "cap" picture over some (CreatePiece
  :1395, Pips.CapLayout :1517)
- in a fight, copies of the buff alerts drawn by the game itself inside an aura
  container (the "Mirror", :5200-5245), because Forever hides buffs from addons
  in combat
- Cooldown Manager helpers: reads Blizzard's buff rows, can hide them, and at
  logout/reload can edit their Edit Mode layout (CDM.Setup :4516, SaveLayouts :4512)
- a setup wizard, an options window, a minimap button, reminders, sounds

## How a player starts it
- First login: the setup wizard (ProcDocSetupFrame, :8811). It opens 6 s after
  PLAYER_ENTERING_WORLD (:5894) unless `ProcDocDB.wizardSeen` is true and
  `wizardStep` is nil (Wizard.Auto :8969). Wizard.Show sets wizardSeen itself (:8960).
- `/procdoc` or `/pd` opens the options (ProcDocOptionsFrame, :8314, :9044-9133).
  Others: `setup` (wizard), `unlock`/`lock`, `test`/`preview`, `hide`, `stacktest
  [name]`, `minimap`, `buffs`, `cdm [on|hide|show]`, `check`, `mirror`, `trace`, `debug`.
- Minimap button ProcDocMinimapButton (:6182), left = options, right = unlock.
  Hidden by `globalVars.minimapHide`. Also in the addon compartment (:9006).
- Saved table: `ProcDocDB`. Settings: `ProcDocDB.globalVars` (defaults :15-48).

## What each part needs before it shows
- Alert pieces: a ticked proc for the player's class, and the proc up (buff read out of a
  fight, or a Cooldown Manager icon or cast signal in a fight), or a test (`/procdoc test`).
  Made on first use, so none exist at login (CreatePiece from LayoutAlert, :1601).
- Mirror copy: only buff procs the game can draw in combat, switched on when a
  fight starts (Mirror.Wants :5280). Not for ability reactions or reminders.
  Off by `globalVars.noMirror` or `/procdoc mirror`.
- Cooldown Manager hiding: `globalVars.cdmHideBuffs` (off by default, :41, :85).
- Minimap button: `globalVars.minimapHide` false (default).

## Set up for a test
- by code, wizard out of the way: `ProcDocDB.wizardSeen = true` and
  `ProcDocDB.wizardStep = nil` before login (it opens 6 s in); if it is open, hide
  `ProcDocSetupFrame`. r:Keep the old values.
- by code, alerts on screen: `SlashCmdList.PROCDOC("test")` runs TestAll(30)
  (:9050), a 30 second preview of every ticked proc with a looping countdown;
  `SlashCmdList.PROCDOC("hide")` stops it (StopTests). NOT KNOWN: whether a class with
  no procs ticked shows anything; whether the preview survives a fade.
- by code, options window: `SlashCmdList.PROCDOC("")` (ToggleOptions :8994).
- by code, minimap button: `ProcDocMinimapButton` exists unless minimapHide.
- out of reach: its locals (GetAlert, Mirror sets, alerts) are in a private API table
  (:6242), no global. Real procs and the in-fight Mirror copy need the class's own
  talents and a fight. Globals it does give: ProcDoc_DumpDB, ProcDoc_OnAddonCompartmentClick,
  ProcDoc_LastError.

## Frames
Named: ProcDocAlertFrame (1x1 centre point, holds nothing; pieces only anchor to it),
ProcDocActionFrame, ProcDocKillFrame, ProcDocCooldownManagerFrame, ProcDocReminderFrame,
ProcDocAuraFrame, ProcDocDBInitFrame (event frames, draw nothing),
ProcDocHiddenCooldownManager (full-screen, alpha 0, holds Blizzard's rows only while
hidden, :3986), ProcDocUnlockBar and its centre guide (arrange mode, DIALOG),
ProcDocOptionsFrame + Tab buttons, ProcDocSetupFrame (windows, DIALOG),
ProcDocMinimapButton (child of Minimap, :6182),
ProcDocAuraContainer (an "AuraContainer" over all of UIParent, the game shows the
Mirror copy buttons in it, :5254).
Unnamed and drawn: the alert pieces (parent UIParent, MEDIUM, fields `alert`, `index`,
`bounds`, `tex`, `timerFrame`, `pipFrame`, :1396-1460) and cap frames (fields `alert`,
`bounds`, `tex`, `flash`, `homeX`, :1526). Reachable only by walking UIParent's children.

## Surprises
- It never sets alpha on a piece, the container or the holder (SetAlpha only on its
  textures, :1573, :1856-1913, :5447; the holder is 0 on purpose). No alpha hook, no
  fade of its own, no mouseover rule. Pieces take the mouse only in its arrange mode.
- Mirror buttons are shown by the game, mid-fight, with nothing of ProcDoc's running;
  the game denies tainted access to a slot's frames in a fight (:5223). NOT KNOWN: whether
  our SetAlpha on ProcDocAuraContainer is allowed or shows in a fight.
- With cdmHideBuffs it SetParents Blizzard's four Cooldown Manager rows to its
  holder out of combat (CDM.ApplyHide :3995); our Cooldown Manager rows and
  Support/CooldownManagerCentered.lua act on the same frames.
- CVars it sets: displaySpellActivationOverlays = 0 when "hide Blizzard overlay" is
  on (:3609, :7998); cooldownViewerEnabled = 1 (:4767, :4818, :4834). Camera, plate and
  minimap CVars: none.
- It writes the Cooldown Manager's Edit Mode layout (C_EditMode.SaveLayouts) at logout.
- Hooks on game code: none. InCombatLockdown checks: 5. One secret check.

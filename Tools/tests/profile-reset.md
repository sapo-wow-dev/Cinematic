# Reset on a built-in profile that was saved over (B245)

Save on a built-in (Cinema, Balanced...) left no way back to its original. The user, 2026-12-27: the way back goes in Reset's
question, nothing new in the menu.
Code: Profiles/Profiles.lua ResetProfile(original), Options.lua CINEMATIC_PROFILE_RESET_ORIGINAL and AskResetProfile.
Offline: Tools/offline/resetoriginal.lua (what each answer does to the settings, the save, the backups; a fight).

## Questions
| Q | Question | Client | Answer | How |
|---|----------|--------|--------|-----|
| Q1 | The question shows Last save, Cancel, Original, their words whole; each button calls its own reset, Escape none? | forever | YES to all: whole, in that order, each its own, Escape nothing | run 1 original, shot |

## Plan tree
Q1 a word cut -> a shorter word. Escape resets -> OnCancel is wired: look for who else handles it.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-27 | resetpopup original (q3dd7, Forever) | Q1: 6 pass, 0 fail, 0 errors; the shot opened | nothing; the gamepad UI's window and retail not run in game |

## Reevaluation before run 4
(Run 4 of the session "Support: secret value error in scroll frames", run 1 here: runs 1 to 3 were the scroll bar's, B243, and settled it.)
- Broke: nothing of this one's: it's a new fix (B245) in the same session, not run in game before.
- Unknown: are the three buttons' words whole in the game's own popup, and in the order Last save, Cancel, Original? Does each button call its own reset? Does Escape reset nothing? What it looks like with the gamepad UI on, and on retail.
- Covers: the first three, in step original. Not the gamepad UI's own window (Tools/offline/reload.lua checks its third button) nor retail. What each reset does to the settings, the save and the backups is offline only (resetoriginal.lua): a real one would change the player's own profile.

# Skycoat support: test ledger
Goal: Skycoat's weather shows on the player frame too, and the Addons page never offers an Add that can't do anything.
Code: Support/Skycoat.lua, FrameGuess.lua (ns.FoundIsThere), UI/AddonsPage.lua, Options.lua

Report (the user, 2027-01-02): snow on the target frame, none on the player frame; Add on SkycoatOnboarding does nothing.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does an alpha set from secret health stay unreadable on PlayerFrame? | forever | yes | rules forever.alpha.secret-sticks, forever.alpha.effective-nil |
| Q2 | Does Skycoat drop its player panel then? | forever | yes: unreadable after CineMode by itself, 0 pictures | qfb10 control |
| Q3 | With ns.NO_SECRET_ALPHA.PlayerFrame, does the alpha stay readable through CineMode? | forever | yes, 30 of 30 reads | qfb10 cine |
| Q4 | Snow on the player frame, fading and coming back with its row? | forever | yes | qfb10 snow, 5 shots opened |
| Q5 | Is the frame's own fade at hidden health all right to look at (the guess from change events)? | forever | as ElvUI's player frame does | Support/ElvUI.lua |
| Q7 | A row below a share (mana under 50%, our default): does the frame come up while the game hides the number? | forever | open | offline it does since 2027-01-02 (keepupreadablematrix.lua; before, never) |
| Q6 | A found name with no frame is not listed? | forever | yes | addonsmart.lua; qfb10 page |

## Plan tree
Q2 no -> something else holds the panel back: the control's log has the alpha, `/skycoat doctor player` says why.
Q3 no -> another writer gives PlayerFrame a secret alpha: find it by a SetAlpha hook before building on.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2027-01-02 | skycoat (qfb10), level 45 druid, Tanaris | Q2 Q3 Q4 Q6: 14 pass, 0 fail, 0 errors | BetterBlizzFrames with Skycoat, and health recovering with CineMode on, not seen |

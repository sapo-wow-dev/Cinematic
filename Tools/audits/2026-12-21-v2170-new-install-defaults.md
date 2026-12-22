# v2.1.70: the error card's words and Roll Vision's Popup location, for new installs and resets (fix card)
Fix: two defaults changed since v2.1.69, each already kept for players who have Cinematic: the Error messages card shows its words with no letterbox (89aff0ab), and Roll Vision's Popup location starts Down (6c969741 and the Roll Vision commits after it). This card names their matrix cells so the release check can tell them from a break.
Found by: release v2.1.70 (fix-card matrices vs v2.1.69: errorcardmatrix 12 cells, rollplacedefaultmatrix 19 cells per client)
Code: Visions/Cards.lua and Visions/CardMoments.lua (error card); Visions/RollWindow.lua, Core.lua DEFAULTS, Migrations.lua (ns.RollPlaceOld steps, the error card's step)
Clients: both
Base: v2.1.69

## Before / after
- Before: a new install, a Reset or an old shared code with no value got the error card on the game's red line over the letterbox (fallback "none"), and Roll Vision's panels to the Right of the rolls.
- After: those get the error card's words with no letterbox, and Roll Vision's panels Down, under the rolls. A player who already has Cinematic keeps what they have: a once-only update writes their old value in (live settings, saved profiles, backups), the same way as the Gains card and the boat cards.

## Who relies on the old behavior
- Players: only new installs, Resets and imports of codes made before the change; existing players' live settings and saved profiles are written by the migrations (the upgrade check passes on their saved settings).
- Other features: the error card's line fallback, Roll Vision's Move controls (placing a panel by hand wins over the default).
- Other addons: none.
- Tests that encode it: errorcardmatrix, rollplacedefaultmatrix, cardlineclearmatrix and cardlinetake (updated to set the new default's letterbox), cardsondefault.

## States (the matrix)
Error card: client x card on/off x boxes x fight x letterbox x HUD. Roll Vision's Popup location: client x what was saved x the path it came in by (fresh, Reset, import, profile, backup).
Test: Tools/offline/errorcardmatrix.lua forever
Test: Tools/offline/errorcardmatrix.lua retail
Test: Tools/offline/rollplacedefaultmatrix.lua forever
Test: Tools/offline/rollplacedefaultmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| error-card | client=forever card=on letterbox=down | game alpha=1 | card |
| error-card | client=retail card=on letterbox=down | game alpha=1 | card |
| roll-place-default | client=forever | right | down |
| roll-place-default | client=retail | right | down |

## Expectations changed
Both matrices pinned the old defaults; each cell above now pins the new one.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/errorcardmatrix.lua | card=on letterbox=down: game alpha | game alpha=1 | card | the user, 2026-12-21: "Add the card" |
| Tools/offline/rollplacedefaultmatrix.lua | Popup location default | right | down | the user, 2026-12-21: "Add the card" |

## Risk
low: new installs and Resets only; existing players keep their values by migration (upgrade check passes). Not covered: the look in game on a fresh install.

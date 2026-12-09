# Welcome: what waits for the window runs when it's closed on the agree page (fix card)
Fix: WoW Forever's and retail's welcome window, closed on its agree page (Not now, the X, Escape), returned before running what waited for it, so the Addon Conflicts window queued at login (Conflicts.lua, ns.AfterWelcome) never opened that login
Found by: checkup 2026-12-09 (Tools/checkups.md, v2.1.45..9ec7bfbb)
Code: Profiles/Welcome.lua: OnClose (the new window's)
Clients: both (Forever and retail: Classic Era keeps the old window, which runs it on any close)
Base: f6fbfa05

## Before / after
- Before: a new player with a clashing addon logs in, the welcome window opens on its agree page, they press Not now: no Addon Conflicts window that login.
- After: the Addon Conflicts window opens a moment after the window closes, as it does after a close on page 1 or 2 (and as the old window always did).

## Who relies on the old behavior
(`python -I Tools/audit.py refs AfterWelcome afterClose2`, every hit read.)
- Players: only new players (the agree page shows until agreed) with something waiting: Conflicts.lua's login window is the only caller.
- Other features: the page-0 close still changes nothing else (no profile, no part left out or loaded, no reload asked).
- Other addons: none.
- Tests that encode it: Tools/offline/welcomeforever.lua's "new: Not now" checks (nothing picked, no part left out: unchanged). No ledger, no engine rule.

## States (the matrix)
The window open or not when something asks to wait for it; closed on the agree page, page 1 or page 2; both clients.
Test: Tools/offline/welcomeaftermatrix.lua forever
Test: Tools/offline/welcomeaftermatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| welcome-after | open=yes page=agree | never ran | ran after the close |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more window a new player sees after Not now, only when an addon clashes (as after any other close). Not proven offline: the Conflicts window opening over the game at a real login (the welcome-window ledger's question).

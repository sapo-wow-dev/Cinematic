# Cards: a Zone card kept away here leaves the game's zone name (fix card)
Fix: ZoneCard.lua's Card() ignored whether Fire refused its card. With the Zone row ticked the game's zone text stayed hidden, so a card kept away by its Show in row (e.g. In CineMode only, out of CineMode), by its look's letterbox bar with none up (No letterbox: Don't show), or by Cinematic being stopped (/cine stop, a safety stop) left no zone name at all
Found by: audit 2026-12-11 finding 4 (the user: "yes, show the game's zone name"; in CineMode the card shows as before)
Code: Visions/Cards.lua: NoBar (from Fire), ns.Cards.Refusal (new); Visions/ZoneCard.lua: On, Hiding, Card, Decide
Clients: both
Base: 8f596afe

## Before / after
- Before: Zone card's Show in row "In CineMode", out of CineMode, you walk into Westfall: no card, and the game's "Westfall" hidden: no name at all. The same with its look in the letterbox's bar (Don't show) and no letterbox, and after /cine stop ("put your UI back") or a safety stop.
- After: the game's own "Westfall" shows there, at once (not after the 0.5/5 s wait for a "Discovered:" line). A Discovered card that comes for the place still hides it, as before. Stopped: the game's zone text shows, no card. Unchanged: in CineMode (the card shows); Not again within, Not on flights, the Subzone row off (none at all, 2026-11-23 rule); a fight's In a fight: Don't show (Fire's own); another addon's zone title (we stand aside).

## Who relies on the old behavior
(`python -I Tools/audit.py refs ZoneCardText HideGameDiscovered IsSuspended Uncover`, every hit read.)
- Players: those with the Zone row ticked and its Show in row limited, or a letterbox-bar look with Don't show; anyone after /cine stop.
- Other features: Discovered's card (Hiding now honors it after an Uncover: its card on screen hides the game's text even for a showing whose Zone card stood aside); ns.ZoneCardTime (On() false when stopped: the login's time of day under the game's name, as with the card off); Fire (NoBar: the same check, moved into a local).
- Other addons: none (yielding to another addon's title: CardOn false, unchanged).
- Tests that encode it: zonecardmatrix (gap, flights, Subzone row off: unchanged), zonecardholdmatrix, discoverwaitmatrix, zonecardgame.lua: unchanged.

## States (the matrix)
Why its card can't show (it can / Show in row / letterbox bar / stopped) x a zone's name or a subzone's x the Discovered card off / on with the place known / on with the place new (its line 0.3 s on), per client: 24 cells.
Test: Tools/offline/zonerefusedmatrix.lua forever
Test: Tools/offline/zonerefusedmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| zone-refused | why=row discover=off | card=none early=hidden late=hidden | card=none early=shown late=shown |
| zone-refused | why=row discover=known | card=none early=hidden late=hidden | card=none early=shown late=shown |
| zone-refused | why=row discover=new | card=discover early=hidden late=hidden | card=discover early=shown late=hidden |
| zone-refused | why=letterbox discover=off | card=none early=hidden late=hidden | card=none early=shown late=shown |
| zone-refused | why=letterbox discover=known | card=none early=hidden late=hidden | card=none early=shown late=shown |
| zone-refused | why=letterbox discover=new | card=discover early=hidden late=hidden | card=discover early=shown late=hidden |
| zone-refused | why=stopped | card=none early=hidden late=hidden | card=none early=shown late=shown |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a Zone card kept away by a setting or a stop; the game's own name shows where none did. A new place with the Zone card kept away: the game's name shows ~0.3 s before Discovered's card takes it. Not proven offline: the real Show in row (stood in), a real /cine stop (stood in: ns.IsSuspended), the game's fade of its zone text.

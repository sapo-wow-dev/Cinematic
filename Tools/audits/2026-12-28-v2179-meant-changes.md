# v2.1.79: the matrix cells that changed since v2.1.78 on purpose (declaration only: no code fix)
Fix: none. Changes the user had OK'd, compared with v2.1.78 by cards older than them.
Found by: release v2.1.79 (prerelease, "audit matrices vs v2.1.78")
Code: none
Clients: both
Base: v2.1.78

## Before / after
- Chat Style (21a3f6f1) has a Font row: a search for "chat font" opens it, not the Chat page.
- Combat Text's Experimental is a skull by the switch (f8b72ca2), no row: a search for "exp" finds Export.
- Chat Style (21a3f6f1) is a new page: v2.1.78 has nothing to turn on or open there.
- The Dungeon cleared card (56d4fd65) has words over and under the dungeon's name: in a bar only the ones under it show, as every such card.
- Range Vision (e3ba5472): Under you's icons are one size, so the second stands 40 from your spot, not 34 on top of the first; the beacon starts above the distance text, which now goes past the debuffs. Both cards of 2026-12-28 compare with 1a0632fe, after that commit; v2.1.78 is before it.

## Who relies on the old behavior
- Players: a search lands on another row; asked in the release review.
- Other features: none known.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| findrank-top | query=chat_font | * | Text > Font [Chat Style] |
| findrank-top | query=exp | * | Export [CineMode] |
| style-game-off | page=chatStyle | no page here | * |
| page-by-name | page=Chat_Style | no page | asked page |
| card-draw | card=cleared | ok | barmeta |
| range-you-icons | with=icon | first up, second at 34 ON IT | first up, second at 40 |
| range-beacon-debuffs | marks=above row=debuff | 28 over the name, clear | 45 over the name, clear |
| range-beacon-debuffs | marks=above row=tworows | 28 over the name, ON THE DEBUFFS | 70 over the name, clear |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/findrankmatrix.lua | chat font, exp | Chat, Experimental | Chat Style's Font, Export | the user 2026-12-28 |
| Tools/offline/carddrawmatrix.lua | card=cleared in a bar | ok | barmeta (pinned in 56d4fd65) | the user 2026-12-28 |
| Tools/offline/stylegameoffmatrix.lua, pagebynamematrix.lua | Chat Style | no page | the new page (pinned in 21a3f6f1) | the user 2026-12-28 |

## Risk
low: declarations and tests only.

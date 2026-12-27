# v2.1.77: the matrix cells that changed since v2.1.76 on purpose (declaration only: no code fix)
Fix: none. Changes the user had OK'd, compared with v2.1.76 by cards older than them.
Found by: release v2.1.77 (prerelease, "audit matrices vs v2.1.76")
Code: none
Clients: both
Base: v2.1.76

## Before / after
- The Chat Bubbles page is gone (aacbf61f): a search for its font and an old favorite of it open Chat.
- Enemy players' names on Never are held too, so they're among the names put back after a fight (f7f4aae2, abee065c).
- A party or raid frame faded back in returns to its own opacity, half here, not to full (630e9e6b).
- Plate names' cost shows after a Detailed recording: two fixes meeting (a64b2070, c0798293).

## Who relies on the old behavior
- Players: what they see is in each commit's subject; each was flagged in the release review.
- Other features: none known.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| findrank-top | query=chat_font | * | Chat [HUD:chat] (page) |
| panel-when | own=on touch=all way=fightopen | * | shows: none; held: yes; after: myName npcAll npcInteractive npcSpecial critters friendMinionNames enemyNames |
| favorite-old-forever | page=Bubble_Style | Chat Bubbles | Chat |
| favorite-old-forever | page=Chat_bubbles | Chat Bubbles | Chat |
| favorite-old-retail | page=Bubble_Style | Chat Bubbles | Chat |
| favorite-old-retail | page=Chat_bubbles | Chat Bubbles | Chat |
| perf-card-detailed | where=inside | record first | * |
| raid-tile-alpha-write | fade=dimmed write=half call=boolean | * | now=0.50 pass=0.50 up=0.50 ours=1 gone=1.00 |
| raid-tile-alpha-write | fade=hidden write=half call=boolean | * | now=0.00 pass=0.00 up=0.50 ours=1 gone=1.00 |
| raid-tile-alpha-write | fade=dimmed write=secrethalf | * | now=0.50 pass=0.50 up=0.50 ours=1 gone=1.00 |
| raid-tile-alpha-write | fade=hidden write=secrethalf | * | now=0.00 pass=0.00 up=0.50 ours=1 gone=1.00 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/lookfeature.lua | looks made | 15, retail 14 | 14, retail 13 (no Chat Bubbles) | the user 2026-12-27 |

## Risk
low: declarations and tests only.

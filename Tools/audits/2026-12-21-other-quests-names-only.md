# Quest tracker: Other quests lists names only (fix card)
Fix: B118, the Other quests section drew every objective line.
Found by: release v2.1.70
Code: UI/QuestSearch.lua: Fill call in the Other quests section
Clients: both
Base: e902261c

## Before / after
- Before: each Other quest row had its objective lines, so the section ran long.
- After: names only, as the section's own comment says; more quests fit.

## Who relies on the old behavior
- Tests that encode it: Tools/offline/questsearch.lua (two checks, changed below). The search list keeps its lines.

## States (the matrix)
Section on/off, room, search up: unchanged; only the row's lines.
No matrix: one call argument; pinned by the questsearch.lua checks (forever, retail).

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/questsearch.lua | a row has its objective lines; the last row shown has its lines | lines shown | name only | user's pick "Names only", 2026-12-21 (relayed by the release session) |

## Risk
low: only the Other quests rows' look.

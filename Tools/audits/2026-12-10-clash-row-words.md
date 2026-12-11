# Conflicts: a found clash row's words can be translated (fix card)
Fix: a found clash row's line and its Theirs/Ours tips were made with ("..."):format(folder) and looked up in L after, so no language could ever translate them
Found by: audit 2026-12-10 (checkup)
Code: Conflicts.lua: ClashRow, About, PickButtons' OnEnter
Clients: both
Base: a918ded0

## Before / after
- Before: a player in any language saw a found clash's row on Addons > Conflicts (and the conflicts window card) say "<Addon> sets this frame's fade too..." and its Theirs/Ours tooltips in English, even once a translation exists.
- After: the three lines come from L["..."] with the addon's name filled in, so a translation shows when there is one. In English nothing changes: the same words.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ClashRow "row.tips" "tips\[" About`, read every hit.)
- Players: none saved; the rows are made at login from db.clashesFound, the words never saved.
- Other features: About() (the Conflicts page row's tooltip, the window's card line) and the pick buttons' tooltip read row.about / row.tips with L[] on them. Support rows (ForeverImmersion's tips, every support file's about) still pass English keys: they keep the L[] at read time (row.translated unset).
- Other addons: none.
- Tests that encode it: Tools/offline/addonclash.lua checks the clash row's group/addon/pick, not its words. No Dev test or ledger reads the words.

## States (the matrix)
The row's kind (a found clash, or a support file's own row), the language (a translation there or not), and which words (the card line, the Theirs tip, the Ours tip). Client both.
Test: Tools/offline/clashwordsmatrix.lua forever
Test: Tools/offline/clashwordsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| clash-row-words | row=clash lang=translated | english | translated |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players in another language once these three lines are translated (none are yet: translations wait for the release). English words are kept exactly. Cost: three L lookups and formats once per found clash row (a few per account, made at login or when found), a field check per tooltip/card draw: nothing measurable, no new garbage per frame. Not proven offline: the real page's row tooltip (the window's card and pick tooltips are what the matrix reads; the page uses the same About()).

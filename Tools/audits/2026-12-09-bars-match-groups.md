# Profiles: the bars choices count their hover groups again (fix card)
Fix: since 5c59149c the Profiles tab's Customize never compared the hover groups, so on the bars card a choice showed as picked (gold) whatever groups were in use: edited groups showed a choice instead of Custom, and on retail Classic group and Retail group (the same but for their groups) both showed picked
Found by: checkup 2026-12-09 (Tools/checkups.md, v2.1.45..9ec7bfbb; 5c59149c)
Code: Profiles/Profiles.lua: ns.SlotPartMatches (and SameWhole, new, beside it)
Clients: both
Base: 6c7b9b74

## Before / after
- Before: Retail group on, then the action bars' hover groups edited on the Mouseover page: the bars card still shows Retail group in gold (not Custom). On retail, Retail group on: Classic group is gold too.
- After: the groups count, whole, as the game uses them (none saved = the default groups): edited groups show Custom; on retail only the choice whose groups are in use is gold. A copy of the default groups counts as the defaults.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SlotPartMatches WHOLE_TABLES hoverGroups`, every hit read.)
- Players: what the bars card shows as picked (gold, or Custom), nothing saved. ns.SlotChoices' showWhenOn and Profiles/Welcome.lua's ApplyBarGroups ask the same match: the welcome window's Cinematic layout switch reads Classic group / Retail group from it; with edited groups it now reads neither (the groups were not the choice's).
- Other features: ns.ApplyPart writes hoverGroups whole (unchanged); EachInSlot unchanged.
- Other addons: none.
- Tests that encode it: Tools/offline/partvalues.lua check 4 (each choice put on then matches: holds); Tools/offline/welcomeforever.lua (its layout switch; run below). No ledger, no engine rule.

## States (the matrix)
The choice put on (Always show, Classic group, Retail group, Cooldown Manager), its hover groups then left as put, a copy of the default groups, or edited (one member gone), and the choice asked; both clients. 48 cells a client.
Test: Tools/offline/barsmatchmatrix.lua forever
Test: Tools/offline/barsmatchmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| bars-match | client=forever put=always groups=edited asked=always | match | no |
| bars-match | client=forever put=classic groups=edited asked=classic | match | no |
| bars-match | client=forever put=retail groups=default-copy asked=retail | match | no |
| bars-match | client=forever put=retail groups=edited asked=retail | match | no |
| bars-match | client=forever put=cdm groups=edited asked=cdm | match | no |
| bars-match | client=retail put=always groups=edited asked=always | match | no |
| bars-match | client=retail put=classic groups=as-put asked=retail | match | no |
| bars-match | client=retail put=classic groups=default-copy asked=retail | match | no |
| bars-match | client=retail put=classic groups=edited asked=classic | match | no |
| bars-match | client=retail put=classic groups=edited asked=retail | match | no |
| bars-match | client=retail put=retail groups=as-put asked=classic | match | no |
| bars-match | client=retail put=retail groups=default-copy asked=retail | match | no |
| bars-match | client=retail put=retail groups=edited asked=classic | match | no |
| bars-match | client=retail put=retail groups=edited asked=retail | match | no |
| bars-match | client=retail put=cdm groups=default-copy asked=cdm | match | no |
| bars-match | client=retail put=cdm groups=edited asked=cdm | match | no |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only what the bars card shows as picked, and the welcome window's layout switch reading it. A player whose groups a settings update changed (a row added to a saved group, Migrations.lua) now sees Custom on the bars card where a choice showed: true, as those groups are no choice's any more. Cost: SameWhole walks a few groups of a few fields per ask, no garbage; asked per choice as the Customize card paints. Not proven offline: the card's gold on screen (Menu Lab draws the tab).

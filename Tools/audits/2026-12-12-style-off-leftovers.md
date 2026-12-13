# A look switched off leaves nothing behind (fix card)
Fix: the Personal Resource and unit frame looks, switched off, left their shine and fade (and some themes' cell lines, grit and cut bar ends) on the bars; the quest tracker's section headers came back a quest name's darker yellow; Enable Style left damage numbers to nobody while the settings window was open
Found by: Tools/offline/switchreload.lua (a switch against a fresh login), 2026-12-12
Code: Style/PersonalStyle.lua (UndressSkin), Style/UnitStyle.lua (UndressSkin: DressBar, ns.DressCastSkin), Style/QuestTrackerStyle.lua (titles keeps each one's own color), Style/GeneralStyle.lua (RefreshAll runs ns.RefreshCombatTextStyle)
Clients: both
Base: b09bb26c

## Before / after
- Before: a bar's skin frame was hidden, but its light, fade and fine work are textures of the bar's own, so they stayed till a /reload; the Personal Resource bars' fill stayed cut to the theme's shape too. The same with the page on and its Border picked as The game's. Section headers were put back in a quest name's 0.75 0.61 0, not the game's gold. Enable Style off: our numbers stopped and the game's came back only as the settings window shut (on: the game's kept drawing till then).
- After: off (or Border: The game's) looks as a fresh login does, the settings window open or shut.

## Who relies on the old behavior
(`python -I Tools/audit.py refs UndressSkin DressCastSkin RefreshAllStyles MarkTitle`.)
- Players: none; what stayed was never meant to.
- Other features: cast bars wearing a unit frame's look take the same way off (ns.DressCastSkin). RefreshAll also runs on a theme pick and a feature switched with its look: the numbers' refresh changes nothing when its answer is the same.
- Other addons: Questie's tracker puts its own back (Support/QuestieTracker.lua), not touched.
- Tests that encode it: none.

## States (the matrix)
Enable Style, each look's own switch and the two Border picks, under three themes (nothing on the frames' bars, a slab, cut bars), on, off, on again, with the settings window open and shut, and off after a fresh login; what's on each look's bars, who draws damage numbers, the section headers' color, the damage meter's fill.
Test: Tools/offline/styleoffmatrix.lua forever
Test: Tools/offline/styleoffmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-off | look=styleGeneral theme=codex when=offopen part=prd | art | clean |
| style-off | look=styleGeneral theme=slate when=offopen part=prd | art | clean |
| style-off | look=styleGeneral theme=forge when=offopen part=prd | art+cut | clean |
| style-off | look=styleGeneral theme=codex when=off part=prd | art | clean |
| style-off | look=styleGeneral theme=slate when=off part=prd | art | clean |
| style-off | look=styleGeneral theme=forge when=off part=prd | art+cut | clean |
| style-off | look=prdStyle theme=codex when=offopen part=prd | art | clean |
| style-off | look=prdStyle theme=slate when=offopen part=prd | art | clean |
| style-off | look=prdStyle theme=forge when=offopen part=prd | art+cut | clean |
| style-off | look=prdStyle theme=codex when=off part=prd | art | clean |
| style-off | look=prdStyle theme=slate when=off part=prd | art | clean |
| style-off | look=prdStyle theme=forge when=off part=prd | art+cut | clean |
| style-off | look=prdBorder theme=codex when=offopen part=prd | art | clean |
| style-off | look=prdBorder theme=slate when=offopen part=prd | art | clean |
| style-off | look=prdBorder theme=forge when=offopen part=prd | art+cut | clean |
| style-off | look=prdBorder theme=codex when=off part=prd | art | clean |
| style-off | look=prdBorder theme=slate when=off part=prd | art | clean |
| style-off | look=prdBorder theme=forge when=off part=prd | art+cut | clean |
| style-off | look=styleGeneral theme=slate when=offopen part=uf | art | clean |
| style-off | look=styleGeneral theme=forge when=offopen part=uf | art | clean |
| style-off | look=styleGeneral theme=slate when=off part=uf | art | clean |
| style-off | look=styleGeneral theme=forge when=off part=uf | art | clean |
| style-off | look=ufStyle theme=slate when=offopen part=uf | art | clean |
| style-off | look=ufStyle theme=forge when=offopen part=uf | art | clean |
| style-off | look=ufStyle theme=slate when=off part=uf | art | clean |
| style-off | look=ufStyle theme=forge when=off part=uf | art | clean |
| style-off | look=ufBorder theme=slate when=offopen part=uf | art | clean |
| style-off | look=ufBorder theme=forge when=offopen part=uf | art | clean |
| style-off | look=ufBorder theme=slate when=off part=uf | art | clean |
| style-off | look=ufBorder theme=forge when=off part=uf | art | clean |
| style-off | look=styleGeneral when=offopen part=header | dark | gold |
| style-off | look=styleGeneral when=off part=header | dark | gold |
| style-off | look=styleGeneral theme=slate when=againopen part=header | dark | gold |
| style-off | look=styleGeneral theme=slate when=again part=header | dark | gold |
| style-off | look=irStyle when=offopen part=header | dark | gold |
| style-off | look=irStyle when=off part=header | dark | gold |
| style-off | look=irStyle theme=slate when=againopen part=header | dark | gold |
| style-off | look=irStyle theme=slate when=again part=header | dark | gold |
| style-off | look=styleGeneral when=offopen part=numbers | nobody | game |
| style-off | look=styleGeneral when=againopen part=numbers | game | ours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only what runs as a setting or theme changes.
Not proven: in game. The way off for cast bars wearing a unit frame's look is the same code, not in the matrix.
Not known: whether party and raid health bars keep the theme's color after Interface Recolor goes off (the recording doesn't hold their starting colors).

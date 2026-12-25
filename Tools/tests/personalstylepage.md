# Personal Resources > Style, one page: test ledger
Goal: the one-page layout draws right with real letters and art, every control works and undoes, your real bars follow it, a druid's second mana bar too, and existing looks stay.
Code: Style/PersonalPage.lua, Style/PersonalStyle.lua (DressForm, MakePersonalSample), Style/PersonalMana.lua, Migrations.lua (personalFormV1), Profiles/Share.lua. Plan: Tools/personal-resources-one-page-plan.md

## Known offline
- personalpage.lua: every view fits; every control changes a setting and Undo puts it back; a choice pointed at saves nothing; the in-game test itself passes in pretend time with stand-in bars.
- prdformmatrix.lua: 144 states a client, only a druid on WoW Forever with the page on changes; retail none.
- prdformkeep.lua: who had the page on keeps the game's second mana bar: live, profiles, reset points, backups, codes.
- prdgradkeep.lua: the mana bar's own gradient starts as the power bar's was, and the power bar's direction as the shared one: live, profiles, reset points, backups, codes.

## Questions
- Do the real letters fit, and does the stage look like the real display? (views, shots)
- Do the real health and power bars follow a height, a texture, a border, and go back? (live)
- Does the game let the second mana bar be dressed in a form, and does ours stay after it hangs it anew? Is it protected? (form, a druid on WoW Forever)
- Do your real health and power bars each take their own gradient, and does the Fades to row draw right (two-color dots) on all five pages? (fades, shots)

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qbbaf) | 2026-12-25 | retail, SHAMAN 90: views controls live cost | 17 pass. Real health and power bars follow a height, a texture and a border, and are the game's again after Undo. 15 controls change and undo. A view drawn again 0.56 ms (0.84 at most), one setting changed 1.9 ms. No errors. | How the page looks: the game's Personal Resource Display was off on this character, so its "Turn on" card covered the page in all 8 shots, and the check read only IsVisible. The test now turns the display on (off again after) and fails on a page that isn't fully seen (personalpage.lua kit covered). |
| - (q9fd3) | 2026-12-25 | WoW Forever, pinned to a druid | nothing: the user was on a mage | split into q6acf (any class) and qeff8 (form, druid) |
| 3 (q6acf) | 2026-12-25 | WoW Forever, MAGE 7: views controls live cost | 17 pass, no errors; the page seen in 7 shots, as the mock; the sample looks as the real bars beside it. Real health and power bars follow and go back. A view drawn again 0.65 ms (1.06 at most), one setting changed 1.8 ms | A druid's second mana bar (qeff8) |
| 2 (qeff8) | 2026-12-25 | WoW Forever, DRUID 43 in Cat Form: form | 10 pass, no errors: the real second mana bar (not protected) takes our height, texture, color and place, after the game hangs and colors it anew too, and is the game's again after Undo; who had the page on keeps the game's till the first change. In the shot the real bars look as the sample | The same in a fight: the form step runs out of a fight |
| 4 (qed54) | 2026-12-25 | retail, SHAMAN: views | 3 pass, no errors; the page seen in 8 shots: real letters fit, the game's art on the stage as in the mock | The shots showed the sample's Cine Mana Bar white with a texture picked (the real bar is blue): fixed after this run, pinned in personalpage.lua use, red before and green after |
| 5 (q4260) | 2026-12-25 | WoW Forever, DRUID 43: fades | 16 pass, no errors. Real health bar fades down, power left to right, each its own; the row and its two-color dots draw right on Personal Resources, Unit Frames, Raid Frames and Nameplates (shots). | Tooltips: its Style was off and its card covered the page (the test now turns each page on and checks its alpha). Darker, left to right looks flat on the game's own personal bar art, which brightens to the right by itself (137 to 253 on the plain mana bar) |
| 5 (q4260) | 2026-12-25 | retail, SHAMAN: fades | 16 pass, no errors, each page on and nothing over it. All five pages seen in 6 shots, Tooltips too: rows fit, dots right, real health and power bars each their own way. | Nothing. Darker, left to right is nearly flat on the default power bar here too. Tooltips on WoW Forever not seen in game |

## Reevaluation before run 4
- Broke: a setup taken for granted twice: the class played, and the game's display being on.
- Unknown: how the page looks in real letters and art, on both games; a druid's real second mana bar.
- Covers: views (retail, display turned on by the test) and q6acf (Forever) show the page; qeff8 the second bar. Not covered: a fight.

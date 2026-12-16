# Text on You: the game's text, mirrored (2026-12-09)

The user's ask: Text on You by default is the game's own floating combat text
about you, exactly, with one difference: its anchor follows the Shoulder Cam.
Cinematic's looks, sides and merging stay opt-in.

The game's own text can't be moved (rule forever.combattext.place-table-taints,
run q8506). So ours mirrors it: made with the game's calls, from the game's own
values, read live; only the start height is measured (a plain twin), and the
shift added.

## Questions (probe: /cine debug gametextmove mirror)

| # | Question | Answer | Run |
|---|----------|--------|-----|
| Q1 | Do AddMessage's displayType, isStaggered, scrollFunction and color reach a hook plain? | YES, all plain (10/10; words secret as known) | qf469 |
| Q2 | Do the game's new text's startX, endY, xDir, isCrit, scrollFunction read plain? | YES (startY secret, so the start is the twin's) | qf469 |
| Q3 | Does a plain twin (CombatTextFont, TOP at startX/startY on WorldFrame, SetText) give a plain GetBottom, and what drop? (q8677 measured 52.5 by pixels) | YES, bottom 330.7, drop 53.3 at 3440x1440. BUT the twin showed on screen ("+46", yellow, big) despite SetAlpha(0): hide it another way | qf469 |
| Q4 | Does our text pinned TOP to WorldFrame BOTTOM draw and move in a fight, no errors? | YES, 10 drawn in a fight, 0 errors, 0 game errors | qf469 |
| Q5 | Pixels: ours (150 right) the same top, height and climb as the game's within 1 px, at 0.15 and 1.4 s, out of and in a fight, stacked ones too? | Rows (px, 3440x1440): 0.18 s bottoms 1037/1037; 1.4 s 993/993 and 864/864; fight 0.16 s three stacked rows 879-900/878-899, 908-929/908-929, 1021-1042/1020-1042; fight 1.4 s 845-865/842-863 (ours 2-3 px = one frame ahead). Fix: step ours from a HookScript on the game's own OnUpdate (same elapsed, same frame) | qf469 |
| Q6 | Does SetFontObject reset a pooled text's SetTextHeight (does the game's start differ after the first message)? Seen in Q5's stacked texts. | stacked rows level, so no | qf469 |
| Q7 | Crit pop (30-60-30 from the top) and Fountain mode | not seen: no crit in qf469, float mode 1 | |
| Q8 | A message the mirror can't use (start unread, or the game's 20 up with a kind on another motion): drawn on the screen's board by the worked-out motion, where the game's would be? (audit 2026-12-09, Tools/audits/2026-12-09-self-text-mirror-unread.md; offline only) | open | |
| Q9 | A mirrored crit at Size 2 cut mid-pop (At most, Clear): the text reused next shows at its own size? (Tools/audits/2026-12-09-self-text-mirror-scale.md; offline only) | open | |

## Built (2026-12-09, after qf469)
- Style/SelfTextStyle.lua: the mirror (TheirNew, TwinBottom, MirrorStart, MirrorPlace, MirrorStep). Its own board on
  a frame at CombatText's strata; stepped from a HookScript on the game's OnUpdate; drawn as the game's OnEvent ends
  (DrewFor), power gains a frame later (combo points), started as far along.
- The twin on its own frame at alpha 0 (Q3's "+46").
- Exact look (SetFontObject + SetTextHeight) only with Size 1, font and edge the game's; else our font, popped by scale.
- Defaults: Motion The game's, Side Over you, Merge repeats off.
- Offline: Tools/offline/selftextstyle.lua section 18 (25 checks), selftextstyletest.lua drives step 6.
- In game: /cine debug selftextstyle mirror (Dev/SelfTextStyleTest.lua step 6): the game's own shown, ours 150 right.

## Confirmed (q7dd4, 2026-12-09, Forever 3440x1440): PASS
- 17 messages mirrored, 0 unread, 1 crit, 0 errors; the twin unseen (alpha 0, no glyph in the shots).
- Pixel rows, game's / ours: 0.15 s 1020-1042 / 1021-1042; 1.4 s 843-865 / 843-865; the crit (-10, DAMAGE_CRIT)
  1047-1073 / 1047-1073 at 0.19 s; at 1.4 s with heals stacked: +54 973-994 and +55 1004-1025 on both, the crit row
  1036-1073 on both.
- q3f7e before it: the same rows (1022-1042, 845-865), stopped by the test's own GetEffectiveAlpha call on a FontString
  (rule forever.fontstring.no-effective-alpha).
- Not seen in game: the crit's pop (0.2 s), Fountain mode, the 20-text drop. Offline only (selftextstyle.lua 18).
- Next crit test: ask to SIT DOWN in the fight (the mob's next hit crits), not "keep fighting".

## Plan tree
- Q1 or Q2 secret: fall back to the kind tables (Style/SelfTextStyle.lua GAME_STAGGER / GAME_CRIT) for that part; list what can differ.
- Q3 secret: the drop from the twin's GetStringHeight, else the pixel-measured 52.5 per screen scale (needs a second screen size to know).
- Q4 fails: pin to UIParent BOTTOM (the same bottom edge: WorldFrame and UIParent bottoms both 0, q8506 read).
- Q5 off by a constant: the twin's measure is wrong; by a growing amount: the scroll inputs differ.

## Runs
- q8506 (2026-12-09): writing textLocations taints AddMessage. Read: textLocations 0/384/0/609 at scale y 1.0, x 1.8; constants 20 lines, 1.9 s, fade 1.3, 25, crit 30-60.
- qb2b9, q8677, q1a0e (2026-12-09): the imitation (Motion The game's) matched side, size and climb by pixels; start 27.5 units high until the drop was set to 52.5 (q1a0e level, stacked texts level).

## Combo texts together (2026-12-16, session "Shoulder cam hub combo point offset")
- q4400 (test bug: arithmetic on a secret place), qfb48 (missed-state: a pair 1.3 s apart), q7d39 (the pair born together: same x, starts 26 apart = the game's own 16 + 10, a line is ~25 tall, so they touch; PASS but the screenshot shows the overlap).

## Reevaluation before run 4
- Broke: I guessed a cause (Lanes placement, "one event") before reading the game's CombatText.lua; its AddMessage spaces by a fixed 16 + textSpacing, and ours copies it word for word, so the overlap is the game's own. The first two runs also checked a looser condition than the user's.
- Unknown: do two texts born together stay apart by a line after MirrorStart adds (line - 16)? Do texts seconds apart keep the game's 26? Is a twin's height the real line height in WorldFrame units on Forever (offline TWIN is 53.3, made up)?
- Covers: comboreal (up >= 30 and the shot) answers the first and the third (its log lines give yPos for both); the second is pinned offline (selftextstyle.lua: a text 0.5 s later under the lowest at 26). Nothing else is open.

# Emote card "Quest window" look: test ledger
Goal: an emote card that looks like the game's quest window (weathered parchment, portrait corner).
Code: Visions/EmoteVision.lua (LOOKS.quest, ns.EmoteQuestFrame; built 2026-12-19, the user: "build"),
Dev/EmoteCardChecks.lua, Dev/EmoteFitTest.lua (step quest), Dev/QuestWindowArtTest.lua.

## Known (game's code export, Forever)
- QuestFrame inherits ButtonFrameTemplate: UI-Background-Rock, _UI-Frame-TopTileStreaks, NineSlice layout
  PortraitFrameTemplate (PortraitFrameBaseTemplate's layoutType), UIPanelButtonTemplate buttons.
- Its parchment is the atlas QuestBG-Parchment (QuestFrame.xml); portrait 62x62 at -5, 7 with TempPortraitAlphaMask.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | The atlases' size, sheet and coords | forever | read; in the run's archived log | run 1 |
| Q2 | Does NineSliceUtil's portrait / no-portrait layout sit well on a 300x118 frame of ours? | forever | YES; one flaw: bottom corners overlap the top ones, a step on the left under the portrait (trim them in the build) | run 1 shots |
| Q3 | Parchment: stretched whole, or cut in nine with mirrored edges? | forever | Cut in nine: torn on all sides; a faint tone seam near the top | run 1 shots |
| Q4 | What else is on QuestFrame (textures, fonts) | forever | Morpheus 18 headings, Friz 13 body / 12 title; RedButton-Exit close; UIPanelButton red buttons | run 1 |

## Plan tree
Q2 yes -> build the card with that layout (portrait = look A, else B). Q2 no -> frame pieces placed by
hand from Q1's coords. Q3 stretched reads well -> SetAtlas; else nine-slice from Q1's coords.

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| qe7ae | 2026-12-19 | questframeart (Forever) 5 pass, 0 errors, 2 shots opened | Q1-Q4 | the built look (long names, 6 emotes, 150%, gamepad icons) |

Offline 2026-12-19: emotelooks ALL PASS (10 quest checks); emote lab 0 new findings with the quest look.
Run 2 asks: Q5 does the built card draw clean in game (cut corners, mirrored parchment, a real face, no
portrait, long name, 6 emotes, 150%, gamepad icons)?
| qfa30 | 2026-12-19 | emotefit quest (Forever) 7 pass, 0 errors, 7 shots opened | Q5 | none |

Run 3 asks: Q6 (the user: "the bottom background looks out of place", picked mock B) does the warmed
stone and the bronze tray behind the emotes draw clean in game: rim inside the metal frame, timer line
under it, six emotes, 150%, no portrait?

| qed7a | 2026-12-19 | emotefit quest (Forever) 7 pass, 1 fail (pad type not read), 7 shots opened | - | Q6 in part: the five cards shot show the tray clean; the two 150% six-emote shots have no card, cause not known |

## Reevaluation before run 4
- Broke: that a passed layout check means the card was on screen when shot (qed7a: two empty shots).
- Unknown: why the two 150% six-emote cards are missing from their shots (hidden, faded, or drawn under
  the backing); whether the cast bar (added after qed7a, the user: "progress bar like the others") sits
  clear of the tray and inside the metal frame.
- Covers: the same seven cards. A new verdict per card records shown, alpha, age, leaving, mouse over,
  strata and level right after its shot; the shots show the bar. Cannot: the pad type (the game's).

| qd8d3 | 2026-12-19 | emotefit quest (Forever) 15 pass, 0 errors, 7 shots opened | Q6 | run 3's two empty shots: not seen again, cause not known |
| qb5bd | 2026-12-19 | emotefit quest (Forever): burnt parchment, frame at 1.25, line 1.9x. 15 pass, 0 errors, 7 shots opened | fits at 100% and 150%, gamepad on | at 150% the line sits right of centre (too wide for equal margins) |
| qaae1 | 2026-12-19 | emotefit quest (Forever): parchment to the bottom, tray and cast bar pulled in. 15 pass, 0 errors, 7 shots opened | matches the picked mock at 100% and 150% | - |

Q6 answer: draws clean: warm stone, tray rim inside the metal frame, cast bar clear under the tray, six
emotes and 150% fit, no-portrait frame right. All seven cards up at their shots (alpha 1.00).

Q5 answer: draws clean: no step under the ring, parchment torn on four sides with no seam, long names whole,
6 emotes and 150% fit, no-portrait frame right. A unit portrait has its own opaque black ground, so a color
under the face never shows (the brown circle was taken out; same picture).

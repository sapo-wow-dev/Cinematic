# Welcome window (WoW Forever): test ledger
Goal: WoW Forever's welcome window is two pages of switches (page 1: Interface, Cameras, Atmosphere; page 2: nine Visions), written live to the player's own profile, with parts with nothing on left out at the close. The controller's side: Tools/tests/welcome-gamepad.md.
Code: Profiles/Welcome.lua (the do-block at the end; every Forever and retail player's window since 2026-12-08, Classic Era keeps the old one); Dev/WelcomeWinTest.lua, Dev/WelcomePadTest.lua; Tools/offline/welcomeforever.lua (`retail` runs every case on the retail stand-in)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A new install: My setup made, page 1 on but the Shoulder Cam, Auto Cams = Sometimes, every Vision off, Quality of Life left out? | forever | YES | offline welcomeforever `new` |
| Q2 | A player on a built-in profile: switches read its setup; a change makes My setup and leaves the built-in's saved settings alone? | forever | YES | offline `cinema` |
| Q3 | Layout: Cinematic = Retail Inspired; + Shoulder Cam = the Shoulder Cam layout; Default + Shoulder Cam = own + the PRD (ownprd)? | forever | YES on the stand-in | offline `layout` |
| Q4 | Auto-hide UI off with the Letterbox on ticks Show outside CineMode, and the bars come up over the full UI in game? | forever | YES: ticked, bars up at once, the full UI over them after the layout settles (1.75 s, shot 144351); the layout back after | q8415 step 4 |
| Q5 | Closed with nothing on a page: the part left out from the next login, no reload, no box? | forever | YES | qa949 step 8 |
| Q6 | Visions left out: switches read off, one on loads them back and asks to reload; the left-out Visions' demos have no play button? | forever | YES | offline `back` |
| Q7 | Both pages laid out in game: cards as tall as each other, nothing over anything, the text box sized to its longest words? | forever | page 2 YES, cards 162/162/162 both pages, shots fine; page 1 YES (the "overlap" was the row's own play button) | qd7ec, q8415 steps 1, 2 |
| Q8 | A play button plays its demo with the Playing notice and Stop, in game? | forever | YES (Tint) | qd7ec step 5 |
| Q9 | The Shoulder Cam waits for its agreement till the close (not written at the click)? | forever | offline YES | offline `layout`; welcomewin step 7 |
| Q10 | The kit test runs clean and puts everything back (profile, made profile deleted, Load boxes)? | forever | offline YES | offline `kit` |
| Q11 | Opening and closing with nothing switched leaves Visions as they were; Quest Vision (no row) on keeps the part; Visions are left out only once a Vision was switched here or a new player's start set them off? | both | offline YES | offline `questkeep` (audit 2026-12-09: the X alone left Quest Vision out) |
| Q12 | The window closing hides the Shoulder Cam's question, and a yes after the close writes nothing? | both | offline YES | offline `shoulderclose` |
| Q13 | The switches grey as a fight starts (from PLAYER_REGEN_DISABLED, lockdown still false then), take no clicks, come back after? | both | offline YES; not run in game | offline `fight` |
| Q14 | Page 0's Edit Mode card: Forever says a layout of Cinematic's own; retail (no layout row, Shoulder Cam keeps yours) says yours are left as they are? | both | offline YES | offline `new` |
| Q15 | Shoulder Cam on (Cinematic layout or your own): fights and an enemy targeted bring up the PRD, not your portrait, which isn't kept up while recovering; Shoulder Cam off: your portrait back? (The user's shot 2026-12-09: both up in fights.) | both | YES: offline both clients; in game forever, the live rules before the fix read portrait AND PRD up | offline `layout`, qffb2 step portrait |
| Q16 | Closed on the agree page (Not now, the X, Escape), what waited for the window (the Addon Conflicts login window) opens a moment after, as after a close on page 1 or 2? (Fix card Tools/audits/2026-12-09-welcome-after-close.md) | both | Forever YES: Not now closed it, what waited ran 0.20 s after; retail open | offline welcomeaftermatrix.lua; run qe190 (welcomewin 2 agreeclose) |

## Plan tree
- Q4 no bars: Show outside CineMode isn't enough with Auto-hide off; read Letterbox.lua's wanted line (LetterboxExtra) and tick what it needs. Bars up: done.
- Q7 overlaps: the log names what covers what; fix Lay / the widths, offline layout can't show it.
- Q8 the demo blocked: the log says why (ShowMeBlocked); the play button greys for that already.
- The Layout and Auto Cams switches aren't clicked in game (they change the player's Edit Mode layout and camera): offline only. Step 4 does flip Auto-hide UI: on a Cinematic layout that moves Edit Mode to the player's own and back; the step checks it came back (qd7ec skipped it there and the letterbox went unchecked).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-07 | welcomewin (queue qd7ec) | Q8; Q7 page 2; hover | Q4: step 4 skipped on a Cinematic layout (fixed: runs, checks the layout comes back). Steps 6, 8 clicked page 2's switches with page 1 up (fixed). Q7 page 1: the log said only "button Button" (fixed: names the row's part and both places). Offline gained a replay of this player's setup (Shoulder Cam, agreed) |
| 2 | 2026-12-07 | welcomewin (queue qa949) | Q4 the setting and the bars (up at once); Q5 in game; vision on My setup | The layout read Modern 1 s after Auto-hide UI went back on: a layout switch waits up to 2.5 s for the UI to fade (fixed: waits 5 s). Its shot caught the UI faded for that switch (fixed: shot after it settles). Auto-hide UI's "button Button": its own play button, inside Overlaps' box round the control and its name (fixed: passed as its own) |
| 3 | 2026-12-07 | welcomewin (queue q8415) | Q4, Q7 | none: 0 fail. The run started on Shoulder Cam's layout, so run 2's put-back had brought it back |
| 4 | 2026-12-07 | welcomewin (queue qd340) | page 1's new look (lines, play triangle, Layout name at the edge, Shoulder Cam words without the agreement once agreed) | its lines' overlap check took in the row's own switch (fixed: checked against everything but its row, and under its switch apart) |
| 5 | 2026-12-07 | welcomewin (queue q32d1) | page 1's look: 0 fail, each line right under its switch (shot 151657) | none |
| 6 | 2026-12-07 | welcomewin (queue qb910) | not released yet: /cine welcome opens the old window, /cine welcome demo the new one (the old one closing) | none: 0 fail |
| 7 | 2026-12-09 | offline welcomeforever (forever, retail) | Q11-Q14 (audit fixes); welcomewin's close step now turns Quest Vision off and switches Heal first | Q13 in game (a fight with the window open). Kit, there on ed43c3af before these fixes: `vision` can't get CineMode with the minimap up on the stand-in; started on Shoulder Cam it stops early (452 lines) and doesn't put back |
| 8 | 2026-12-09 | welcomewin portrait (queue qffb2) | Q15: 12 pass, 0 errors; read through the frames' own rules, no fight on screen | a real fight with the Shoulder Cam on from the welcome window (unreleased window: no migration needed) |

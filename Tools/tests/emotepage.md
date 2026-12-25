# Emote Vision, one page: test ledger
Goal: the page draws right with real letters, faces and the looks' own art, every emote the game has is a chip, the card's buttons can be reordered, and it stays cheap.
Code: Visions/EmotePage.lua, UI/CardKit.lua, Visions/EmoteVision.lua (ns.EmoteParts). Mock (OK'd by the user 2026-12-25): Tools/emote-vision-menu-mock.src.html

## Known offline
- emotepage.lua (both clients): every control changes a setting, chips add, remove, search and stop at six, the order moves, an emote the game lacks keeps its place, looks picked and pointed at, off means nothing clicks. "kit": the game test itself runs to its end.
- emotepagekeep.lua: a tab that was off keeps what it showed (live, profiles, reset points, backups, deleted, shared codes).
- emotewrongline.lua: no Welcome chip in French.

## Questions for the game
1. Do the letters, faces and art show and fit? views, its shots
2. How many emotes are there, are any names cut? emotes
3. Does a dragged button land where it was let go, and is each place to grab over its button? emotes
4. Do all the looks fit their tiles with the game's art? looks
5. Does the eye play the cards, and does Show in open the editor? playing
6. What does it cost? cost

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qafc4 | 2026-12-25 | /cine debug emotepage (all 6 steps, both clients: 31 pass, 4 fail each) | 1 yes: matches the mock, but the two edit boxes had sharp corners (fixed). 2: 258 chips, none cut. 3 yes. 4 yes: 14 looks fit; its "outside its frame" fails were the check ignoring scale (Dev/TestSteps.lua, fixed). 5 yes. 6: home 1 ms, a moment 16-17 ms, a chip 5 ms, the looks opened 63-66 ms (now one card at a time) | whether the cards shown at once were the 66 ms: the step timed the view as a whole, and never went between views |
| qd627 | 2026-12-25 | /cine debug emotepage views cost (both clients: 14 pass, 1 fail each) | The looks: 66 to 17 ms, and the 14 cards shown at once were it (45-46 ms measured alone). Rounded boxes right, layout check clean (11 and 10 views, 0 wrong). New: a moment opened from home 113-115 ms (258 chips shown at once); now 24, the rest a few a frame | that fix in game: run 1 only timed a moment opened over itself, so this hitch showed first here |
| (crash) | 2026-12-25 | the /reload after qd627, both clients | WoW itself crashed (ACCESS_VIOLATION) about 0.5 s in: Rounded() moved the edit boxes' regions to another frame (engine rule all.editbox.regions-stay). Now only seen through | that a /reload is clean after the Campfire view: check both Errors folders for a new *_Crash_* after the next run; the queue calls a crashed reload DONE, its results are saved first |
| qd89c | 2026-12-25 | /cine debug emotepage views cost (both clients: 15 pass, 0 fail) | The /reload after it is clean on both (no new crash report; Forever still running 47 s after, retail played on for 20 min). A moment from home 15-17 ms (was 114), the looks 11-13 ms (was 66), a chip 2-3 ms. Boxes and views right in all 14 shots | nothing |

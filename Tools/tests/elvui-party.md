# ElvUI party frame and the Party frames row (/cine debug elvuiparty)

Case: a player's report 2026-12-18, "How do I get my ElvUI party frame to fade out?" (version, client and settings unknown).

## Runs
- q737b: ElvUI not loaded, setup failed (test bug).
- q2fd3: ElvUI enabled alone, never loaded (ElvUI_Libraries, its RequiredDeps, was off too).
- qd582: 10 pass, 2 fail, solo with ElvUI's own sample frames (UF:HeaderConfig). CineMode off: frame up. CineMode on with the row as it comes: header on screen alpha 0.00, member 0.00, the row reads unticked. Back with CineMode off: up. The 2 fails were my wrong expectation (row "ticked by default": Party frames is not in CINE_SHOW_DEFAULT, Frames.lua:4684).
- q77ce: 10 pass. Step 3 skipped as proven, so step 4 ran with CineMode off (cine="false"): its "stays up" proved nothing. Fixed: step 4 turns CineMode on itself.

## Reevaluation before run 4
- Broke: I read the Party frames row as ticked by default; it is not, so ElvUI's frame fades out of the box. The first two runs failed on setup (ElvUI and its required ElvUI_Libraries off for the character).
- Unknown: does the frame fade with the row ticked staying up (step 4)? Does a real party member's frame fade the same as the sample frames? Why the player's does not fade (version, settings and other addons unknown).
- Covers: step 3 (default fades) and step 4 (ticked stays up), solo with sample frames. Not a real party member, not the player's setup: that waits for their /cine log and /cine why.

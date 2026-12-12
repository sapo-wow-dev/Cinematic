# Whisper Messenger support: test ledger
Goal: Whisper Messenger's floating icon fades in CineMode, comes up with chat (and chat with it), and stays up while a whisper is unread or its window is open (rudy, Discord, Forever, 2026-12-12).
Code: Support/WhisperMessenger.lua, ns.KEEP_UP and ns.WakeFramesPass (Frames.lua), its Inspect line (UI/Why.lua), the saved Hover Groups' update (Migrations.lua, whisperIconHoverV1); Dev/WhisperMessengerSupportTest.lua (`/cine debug wmsupport`); offline: Tools/offline/whispermessenger.lua (the support on the real pass), Tools/offline/whispermessengerkit.lua (the test itself). Forever only: not installed on retail.
Notes on the addon: Tools/addon-kit/addons/WhisperMessenger.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Is the icon faded by its own row, and does it stay gone in CineMode? | forever | YES: gone, and stays gone 4 s (shot 153850) | q0266 hide |
| Q2 | Is its unread badge the one child with a single text, in the real addon? | forever | YES: the one child with a single text, up with "1" on a real whisper | q0266 found, qa962 |
| Q3 | Does the mouse on chat bring the icon up, and on the icon bring chat up? | forever | YES both ways | q0266 hover |
| Q4 | Does an unread whisper bring it up and keep it up? Does the Chat page's setting off stop that? | forever | YES with a real whisper: up in 1.3 s, stays up, the setting off stops it, marked read it goes in 2.8 s (shot 154530) | qa962 unread |
| Q5 | Does a whisper to yourself count as unread? | forever | YES, sent to first and last name | qa962 unread |
| Q6 | Does the icon stay up in its open window's header, and go once closed and read? | forever | stays up in the header: YES (shot 153942); closed: goes | q0266 window |
| Q7 | Does its own transparency still work outside CineMode, and not bring it back while faded? | forever | YES: 60% out of CineMode, stays hidden in it | q0266 clear |
| Q8 | Is its minimap icon on the Addon buttons row? | forever | YES (minimapaddons) | q0266 minimap |
| Q9 | Any other frame of its on screen that nothing covers? | forever | no: every frame on screen covered, 0 differences from no addon (621 probes) | q2bf6 |

## Runs
- q0266, 2026-12-12, forever: 26 pass, 0 fail. The log said "your own whisper counts as unread: false", but the whisper never arrived (the first name alone), and the test's own badge stood in without a SKIP; found in the shot. Now: the full name, what the game answered is logged, a stand-in is a SKIP, and reading a real one is checked.
- q2bf6 (addon kit), 2026-12-12, forever: Whisper Messenger clean, its two rows (Addon buttons, its icon) hide, stay hidden and come back; diff.py 0 FAIL. The same trip ran HealKit (another session's).
- qa962 (steps 1 5 9), 2026-12-12, forever: 7 pass, 0 fail, 0 skip. Every question closed.

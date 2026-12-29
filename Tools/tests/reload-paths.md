# Reload paths: test ledger
Goal: every reload a player starts from Cinematic (Reload button, Reload key, popups that reload) reloads on Forever, where ReloadUI from addon code is blocked; retail unchanged.
Code: QoL/Reload.lua (ns.Reload, cineReload popup cover, CinematicReloadKey override, secure Reload button), Core.lua / Options.lua / Profiles/*.lua popups, Dev/AddonTest.lua solo.
Tests: Tools/offline/reload.lua (both clients, prerelease), Dev/ReloadPathsTest.lua (/cine debug reloadpaths [full]).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | ReloadUI from a timer blocked? | forever | YES, blocked | run 1 step 1; rule forever.reload.addon-code-blocked |
| Q2 | Popup with OnAccept = ReloadUI blocked? | forever | NO, reloads | run 1 step 2 |
| Q3 | Secure Reload button (LeftButtonUp, useOnKeyDown false) reloads? | forever | yes | run 1 step 3 |
| Q4 | Override binding click on the secure key button reloads? | forever | yes (SHIFT-/, ActionButtonUseKeyDown on) | run 1 step 4 |
| Q5 | Cover over a popup's button 1 / button 3 runs its work, then reloads? | forever | yes (language, turn off, reset button 3, ask) | run 1 steps 5-8 |
| Q6 | Popup OnAccept as a Lua closure calling ReloadUI: blocked? | forever | open, not needed (covers work) | - |
| Q7 | All paths on retail | retail | open; offline says ReloadUI as before | Tools/offline/reload.lua |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-11-23 | /cine debug reloadpaths | Q1-Q5: 7 pass, 0 fail | Q6 not probed (not needed); Q7 retail not run. The prompt box hid the popups' buttons: TestPrompt now goes below any open popup. All Forever steps marked proven. |

## Since run 1
2026-12-28: the Reload button on the screen is gone (the user: "Remove both"), step button with it. QoL/Reload.lua's events are a plain frame of their own now, not the button's, so the key and the windows coming back are asked again:
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q8 | The Reload key still reloads with the button gone? | forever | yes (SHIFT-/), and no button on the screen | run 2 (q16de) |
| Q9 | A window open at the key's reload comes back (Keep windows open)? | forever | yes (World Map) | run 3 (q5850) |

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 2 | 2026-12-28 | reloadpaths key windows (forever, Elwynn Forest, q16de) | Q8: 2 pass, 1 fail, errors +0, blocked +0 | Q9: test bug. ToggleFriendsFrame opens SocialUIFrame now, never FriendsFrame, so no listed window was up to keep. The step opens the World Map now, and stops before asking for the key if it isn't up. |
| 3 | 2026-12-28 | reloadpaths key windows (forever, Elwynn Forest, q5850) | Q8, Q9: 3 pass, 0 fail, errors +0, blocked +0 | nothing open on Forever; both steps marked proven |

Found on the way: QoL/Reload.lua's list has FriendsFrame, not SocialUIFrame, so the Social window isn't reopened (from before this change).

# CineMode: a chat window's button strip follows Opacity while hidden between passes too (fix card)
Fix: with Opacity while hidden above 0, a chat window's button column strip flickered between the chat buttons' faint level and their raw fade (lower) as they faded: the passes in between used the raw fade, the whole pass the drawn one
Found by: checkup 2026-12-10 (3495379e)
Code: Frames.lua: ns.UpdateFadingFrames (the chat button block)
Clients: both
Base: 9e7b1424

## Before / after
- Before: Opacity while hidden at 30% (the CineMode tab's, or the chat button's row's own): as the chat buttons fade in or out, the dark strip of the window's button column jumps between their 30%-and-up level (each whole pass, 4 a second) and below it (every frame in between): a flicker.
- After: the strip is at the buttons' drawn alpha (their floor up to full) every frame, as the whole pass has it. At 0% nothing changes.

## Who relies on the old behavior
(`python -I Tools/audit.py refs UpdateFadingFrames chatButtons CHAT_BUTTON_COLUMNS DrawnAlpha hiddenAlpha`, read every hit.)
- Players: only those with Opacity while hidden above 0 (new in 3495379e, unreleased); at 0, ns.DrawnAlpha is the raw alpha.
- Other features: the whole pass (Frames.lua ~16767) already uses ns.DrawnAlpha for the strip; the steps now match it.
- Other addons: Support/ElvUI.lua, EllesmereUI.lua claim "chatbuttons" link parts: not this column strip.
- Tests that encode it: fadecheap.lua, framesdirty.lua wrap ns.UpdateFadingFrames (counts and rows, not the strip); hiddenalpha.lua doesn't look at the strip. None pins the old raw strip.

## States (the matrix)
The floor (none, the CineMode tab's 30%, the chat menu button row's own 30%); the fade's way (out into CineMode, in out of it); looked at after a whole pass or after the steps in between.
Test: Tools/offline/hiddenalphachatmatrix.lua forever
Test: Tools/offline/hiddenalphachatmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| hidden-alpha-chat-strip | floor=tab30 after=steps | strip=raw | strip=drawn |
| hidden-alpha-chat-strip | floor=row30 after=steps | strip=raw | strip=drawn |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with Opacity while hidden above 0 (unreleased), while a chat button fades. Pinned: no floor unchanged, the whole pass unchanged, both ways, both clients. Not proven offline: the strip on a real Classic chat window's button column in game (the stand-in column takes SetAlpha only).
Performance: the steps run every frame while something fades; per chat button one ns.DrawnAlpha call (a field read and a multiply) in place of a field read: no garbage, no game API.

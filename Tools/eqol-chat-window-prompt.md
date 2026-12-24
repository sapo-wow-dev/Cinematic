Implement and test two fixes from a player report. Bug list rows B44 and B45 (`python -I Tools/bugs.py list --all`). Read both rows first.

The report: a player with EnhanceQoL (EQOL) says Cinematic doesn't hide EQOL's chat window. On the Find frames tab, `EQOLChatLinkReceiver` is guessed as "Chat window", but Load prints: "EQOLChatLinkReceiver holds frames that fade with the Chat menu button row on the HUD page: set it there." They can't find a HUD page. The social button inside the window does hide.

Rules for this work: never assume (list guesses under "not known"), tests first and queued without asking (/test skill, ns.TestKit.Define, `Tools/testqueue.py add` with --answers, background wait), a "Performance:" line in your reply (how often it runs, garbage, game calls), existing players' settings untouched, American English, no translations until release, a What's new check before any commit, never post the player reply.

## Part A: the message names a page that doesn't exist (B45). Do it first, no EQOL needed.

Checked facts:
- Frames.lua `ns.HeldRowMessage` (about line 2143) and `TellFollowedRow` (about line 18043) say "on the HUD page". Since 2026-11-16 the HUD page's sections are icons of their own (Options.lua `HUD_ICONS`: Chat, Unit Frames, Action Bars, Minimap...), and no icon is labeled "HUD". The row `chat` is "Chat window" under the Chat icon.
- Same wording in `Support/CooldownManagerCentered.lua:13`, `Support/EllesmereUI.lua:285`, `:655`, and `Options.lua:218` (a link labeled "HUD »", check what it really opens).
- `/cine find row:chat` and `/cine find row:chatmenu` are the exact ids (find_ids.py).

To do:
1. Make each message name the real place a player sees: the icon and the row, ideally from the row's own data (HOVER_ROWS / ROW_SECTIONS / HUD_ICONS), not a hand-written page name per row. One name per thing: use the menu's names.
2. Give the exact `/cine find row:<key>` in the message when the row is known, so they can click through.
3. Offline check (Tools/offline, run through many.py if more than one): every row key in HOVER_ROWS yields a message whose page name exists in the menu, and no message in the code still says "HUD page". Tighten it so a renamed icon fails.
4. Mark B45 fixed with `python -I Tools/bugs.py fixed B45 <commit|uncommitted>`.

## Part B: support for EQOL's chat window (B44). Needs the 13.30.0 beta.

Checked facts:
- The window is optional, off by default (Chat Window settings), first in 13.30.0-beta5 (2026-12-11), newest beta9 (2026-12-13). Its changelog says it will also ship outside betas. It has changed in every beta since beta5, so read the version actually installed.
- The EQOL installed in `_forever_/Interface/AddOns` was 13.29.0 on 2026-12-13: no `EQOLChatLinkReceiver` anywhere in it. Check the version first (`## Version` in EnhanceQoL.toc and EnhanceQoLChatSocial.toc). If it is still 13.29.0, STOP and tell the user to install 13.30.0-beta9-forever from CurseForge (Files tab, not the Install button, then restart the game). Never download it yourself. If the stable 13.30.0 is out, use that instead.
- Its GitHub repository (R41z0r/EnhanceQoL) returned 404, so the installed files are the only source.
- Load is refused because `EQOLChatLinkReceiver` holds a built-in frame of a HUD row (`ns.HeldBuiltIn`, Frames.lua ~2111): very likely the game's `ChatFrameMenuButton`, but not known.
- Model to copy: `Support/Chattynator.lua` and `Tools/addon-kit/addons/Chattynator.md` (a chat replacement: finds its windows with a scanner, fades them with the Chat window row, links the first window to the main window's panel, yields chat history and copy to its own).

Not known (find out by reading its code and probing in game, one wide run):
- Which frames the window and its tabs are, named or not, and what its fade does (does it set its own alpha like Chattynator's windows?).
- Whether it replaces the game's ChatFrame1 or sits beside it, and what the game's chat does when EQOL's is turned off (EQOL's changelog says reload after turning it off).
- Whether EQOL keeps its own chat log and copy, as a feature clash with Cinematic's Keep chat history and Copy chat button.
- Which game chat buttons it moves into its frames, and the detached tabs it can create (each its own frame?).
- Whether the Chat page's peek (a message brings the window up), Background and typing/input box behavior reach it.

To do:
1. Run /addon-support for "EnhanceQoL chat window" (scan_addon.py, the addon kit, the ready recipe: the tests turn the window on themselves, with the exact clicks if not scriptable). Gate with `ns.AddonUp`. The module is a separate load-on-demand addon (EnhanceQoLChatSocial): wait for it (`ns.WhenAddonLoads` may not fire for it; check).
2. Write `Support/EnhanceQoLChat.lua` (or extend an existing EQOL support file if one fits: only Plates/PlateParts.lua mentions EQOL today): its row on the Addons page, its windows and tabs faded with the Chat window row, the Why window naming it, and a refusal message from Load that no longer sends the player to a row that can't hide the frame.
3. Per fix a card and matrix (/audit): old code vs new, every state touched declared.
4. Test through the kit (`ns.TestKit.Define`, gamepad = true/false set, CineMode ON): window on, then each of: hidden in CineMode, up for a new message, up while typing, tabs, a detached tab, window turned off and reloaded. Screenshots reviewed one by one. Errors after the run listed with owners.
5. Mark B44 fixed. Draft the player reply update only (`eqol-chat-window-reply.md` exists in the repo root, gitignored).

Performance: the scanner runs every scan pass; find frames by the window's own fields, not by walking all of UIParent's children each time, and keep a kept answer (weak-keyed set) so a found window isn't looked up again.

Report at the end: what is checked, what is still a guess, which runs were made, the bug rows changed.

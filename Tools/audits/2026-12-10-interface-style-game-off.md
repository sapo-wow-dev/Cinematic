# Style: Interface pages Off at the game's look (fix card)
Fix: every Style > Interface page read On for a player who never touched Style, as if Cinematic repainted their UI, while each drew the game's own look
Found by: the user, 2026-12-10 ("if a style section is just defaulting to the games we turn it off ... bloat is a concern ... I would like it to show off ... to help reduce player visual impact of the addon")
Code: Style/StylePages.lua: ns.STYLE_GAME_OFF, ns.styleChanges, ns.StylePageChanges, ns.SettleStyleToGame; each page's default (ActionBarStyle, MinimapStyle, PersonalStyle, RaidStyle, TooltipStyle, UnitStyle, UI/Bubbles, UI/CooldownRing, Core's handlePlateStyle); Style/StyleThemes.lua: SWITCHES, PART_PATTERNS, PlainSwitch, ns.ApplyStyleTheme; Migrations.lua: ns.StyleGameOffForOld, ns.StyleGameOffForImport, ns.StyleGameOffOnce; Core.lua PLAYER_LOGIN; Profiles/Profiles.lua: ns.SetProfile, ns.ResetProfile; Profiles/Share.lua: defaultsSince; Options.lua: ResetPage; Profiles/Welcome.lua: SET.layout
Clients: both
Base: HEAD

## Before / after
- Before: Unit Frames, Personal Resources, Raid Frames, Action Bars, Cooldown Manager, Nameplates, Chat Bubbles, Tooltips and Minimap all read On to start, and The game's theme turned the first six back on. They drew the game's own look (each page's own check, Tools/inert-plan.md, already let them rest), but the hub said Cinematic was styling everything.
- After: each starts Off. On an update, every one of them that is on but changes nothing from the game's look is turned off once at login. One you dressed stays on with its look, in your settings, your saved profiles and a shared code from before. A theme of ours turns its pages on (now the minimap and the nameplates too). The game's theme puts back every look it reaches and turns those pages off, and leaves on a page whose own setting it doesn't reach. A profile loaded or reset, and a page's Default, turn off a page left at the game's look. The welcome window's Cinematic layout turns on Nameplates (Forever) and Unit Frames for its themes, and turns off only what it turned on, once back at the game's look. Name Style (names over heads) is never touched.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ufStyle handlePlateStyle minimapStyle ApplyStyleTheme`, read.)
- Players: their live settings hold every switch (written at login), On: the update turns off those at the game's look, which draws the same. Saved profile copies left the switch out as equal to On: written On (ns.StyleGameOffForOld) so a dressed page keeps its look; their load then settles. Shared codes from before (defaultsSince under 20261210): the same on import. Reset points and backups: not pinned, as the other default steps (a Reset brings the new defaults where it's silent).
- Other features: the built-in profiles' bases (none of their modules sets these switches; Only the UI pages turns them off, as before). The welcome window's Cinematic layout (its plate Quick theme and your cast bar's need Nameplates and Unit Frames on: turned on with it). The See it first demos (ShowMe.lua's unitStyle/plateStyle: read these switches; a profile without them now says so, which is true). Style themes (they force their pages on; minimap and nameplates added).
- Other addons: Support files ask ns.StyleOn for Tooltips, Bubbles, Minimap (ElvUI, EllesmereUI, DaylightUI, FlareUI, Leatrix Plus): a page that's off lets theirs win in Addon Conflicts, as it should; their rows read so.
- Tests that encode it: the 59 offline tests that touch these switches give the same results on HEAD and on the new code (they set the switches they need). check.lua's "picked a profile: key is its base's" holds (the bases' switch is Off, the settle only writes Off).

## States (the matrix)
The page (all ten), its look (the game's, or one setting of its own changed), and how the player gets there: a fresh install, an update, a saved copy from before, a shared code from before, The game's theme picked with the page on, a theme of ours picked, the profile reset. Combat Text's "game's look" is every "By" the game's (its defaults draw ours).
Test: Tools/offline/stylegameoffmatrix.lua forever
Test: Tools/offline/stylegameoffmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-game-off | look=game | switch=on dressed=no | switch=off dressed=no |
| style-game-off | look=changed path=themegame | switch=on dressed=no | switch=off dressed=no |
| style-game-off | look=changed path=reset | switch=on dressed=no | switch=off dressed=no |
| style-game-off | look=changed path=fresh | switch=on dressed=yes | switch=off dressed=no |
| style-game-off | look=changed path=themeours page=cdmStyle | switch=on dressed=yes | switch=off dressed=no |

(The last two are a setting changed with the page off on a fresh install: its rows are greyed then, so no player gets there; the page's Enable On draws it.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/profile-settings-forever.txt, -retail.txt | Auto-Hide UI's and Blank Slate's settings against their base | ufStyle, prdStyle, rfStyle, abStyle, handlePlateStyle, bubblesStyle, tooltipStyle, minimapStyle = false listed (off against an on default) | not listed (off is the default now; both profiles still have every page off) | the user 2026-12-10: "Yes, update + commit" |

## Risk
medium: every player on the update sees the Interface pages that drew nothing of theirs read Off. Nothing drawn changes: each page off reads its defaults, and its own "changed" check (the inert answer its code already went by) said nothing differed. Pinned offline: 140 cells, both clients; no dressed page loses its look on any path.
Not proven offline (the one in-game run, Dev/StyleGameOffTest.lua):
- The login step on a real update (StyleGameOffOnce at PLAYER_LOGIN, the character's profile in).
- The Style hub drawn with the rows Off, and the frames looking as before (unit frames, action bars, nameplates, tooltip, minimap).
- The welcome window's Cinematic layout turning Nameplates and Unit Frames on with its looks, and off again.
- A theme of ours and back to The game's in the real game.

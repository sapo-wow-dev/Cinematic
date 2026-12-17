# Overview: Off / CineMode / Always back as a rounded dropdown (fix card)
Fix: 325e8c4b (unreleased) hid the hub tabs, whose cards were the only place the Allow outside CineMode ticks (outsideCine*) were set; the Overview rows had only an on/off pill, so no menu control set them (bug list B86).
Found by: player case 2026-12-17 (a /support question on where Letterbox's outside-CineMode setting is)
Code: UI/OverviewPage.lua (MakeDrop, the menu, RowMode, Repaint), Options.lua (Apply, ns.OutsideTicksOf, ns.OutsidePicked, ns.OutsideInertLine, ns.OutsideApply)
Clients: both
Base: HEAD

## Before / after
- Before: on the Overview, every row had one on/off pill. A page that works outside CineMode (Tint, Letterbox, nameplates, audio, cameras, every Vision, and the Effects and Cameras headings) could not be set to Always from the menu.
- After: those rows (and the two headings) show a rounded dropdown, Off, CineMode or Always, in the pill switch's own colors; a pick writes what the old cards wrote. Rows with no such choice keep the pill.

## Who relies on the old behavior
(`python -I Tools/audit.py refs outsideCineLetterbox outsideCineTint FlipPageSwitch HubOverview`, read.)
- Players: no saved setting changes, no migration. v2.1.63 players still have the hub cards; v2.1.64 would have lost the control without this.
- Other features: the old hub tabs (hidden, still built) share the same writes now (Options.lua Apply); the Welcome window and profile modules set the same keys.
- Other addons: none.
- Tests that encode it: Tools/offline/overview.lua (the pill's Off and On on a free row: kept, the pill is still painted), Tools/offline/hubcards.lua (the cards' Always: passes, same writes).

## States (the matrix)
The row's page, its page switch (on, off), its Allow outside CineMode tick (on, off), the client. Pages with the choice: Tint, Letterbox, Heal Vision, Audio, Quest Vision; without: Weather, Screen Effects.
Test: Tools/offline/overviewoutsidematrix.lua forever
Test: Tools/offline/overviewoutsidematrix.lua retail

## Meant to change
Only these cells may change; a page with the choice shows the dropdown, not the pill; what it reads is unchanged.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| overview-outside-cinemode | page=Tint switch=on tick=on | control=pill reads=Always | control=dropdown reads=Always |
| overview-outside-cinemode | page=Tint switch=on tick=off | control=pill reads=CineMode | control=dropdown reads=CineMode |
| overview-outside-cinemode | page=Tint switch=off tick=on | control=pill reads=Off | control=dropdown reads=Off |
| overview-outside-cinemode | page=Tint switch=off tick=off | control=pill reads=Off | control=dropdown reads=Off |
| overview-outside-cinemode | page=Letterbox switch=on tick=on | control=pill reads=Always | control=dropdown reads=Always |
| overview-outside-cinemode | page=Letterbox switch=on tick=off | control=pill reads=CineMode | control=dropdown reads=CineMode |
| overview-outside-cinemode | page=Letterbox switch=off tick=on | control=pill reads=Off | control=dropdown reads=Off |
| overview-outside-cinemode | page=Letterbox switch=off tick=off | control=pill reads=Off | control=dropdown reads=Off |
| overview-outside-cinemode | page=Heal Vision switch=on tick=on | control=pill reads=Always | control=dropdown reads=Always |
| overview-outside-cinemode | page=Heal Vision switch=on tick=off | control=pill reads=CineMode | control=dropdown reads=CineMode |
| overview-outside-cinemode | page=Heal Vision switch=off tick=on | control=pill reads=Off | control=dropdown reads=Off |
| overview-outside-cinemode | page=Heal Vision switch=off tick=off | control=pill reads=Off | control=dropdown reads=Off |
| overview-outside-cinemode | page=Audio switch=on tick=on | control=pill reads=Always | control=dropdown reads=Always |
| overview-outside-cinemode | page=Audio switch=on tick=off | control=pill reads=CineMode | control=dropdown reads=CineMode |
| overview-outside-cinemode | page=Audio switch=off tick=on | control=pill reads=Off | control=dropdown reads=Off |
| overview-outside-cinemode | page=Audio switch=off tick=off | control=pill reads=Off | control=dropdown reads=Off |
| overview-outside-cinemode | page=Quest Vision switch=on tick=on | control=pill reads=Always | control=dropdown reads=Always |
| overview-outside-cinemode | page=Quest Vision switch=on tick=off | control=pill reads=CineMode | control=dropdown reads=CineMode |
| overview-outside-cinemode | page=Quest Vision switch=off tick=on | control=pill reads=Off | control=dropdown reads=Off |
| overview-outside-cinemode | page=Quest Vision switch=off tick=off | control=pill reads=Off | control=dropdown reads=Off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the Overview's rows for 11 pages and 2 headings look different; every pick goes through the same writes as the old cards (offline overview.lua picks through every dropdown, 13 of them). Not proven offline: the rounded ends of the pill art cut in three, the caret and the colors in game, the menu's place and its closing on a click elsewhere (frames are stand-ins offline); the Menu Lab shows no new finding on the Overview (3 new ones are on the Profiler page's Performance mode in the Russian state, not from this change).

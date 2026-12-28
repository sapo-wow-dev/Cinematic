# Rule editor: its "..." menu (fix card)
Fix: Escape with the menu open closed the editor and left the menu; Follow a row kept a rule half typed
Found by: release review of v2.1.78 (B259, B260), 2026-12-28
Code: UI/RuleEditor.lua: MenuTookEscape (new), the three Escape handlers, FollowMenu
Clients: both
Base: a10b62b3

## Before / after
- Before: Escape went to the editor whatever was open over it. Picking a row in Follow a row left what was typed as the row's own rule, finished or not, for when it stops following.
- After: Escape closes the menu first, then the editor. Follow a row closes the editor as any other way does (a rule not finished goes back to the one it had), then follows.

## Who relies on the old behavior
- Players: none.
- Other features: the gamepad UI's own menu takes Escape itself (Skin.lua). In a fight, with no box typed in, the game has the key, as before.
- Other addons: a menu of theirs open at that moment closes first too, as the game's own Escape does.
- Tests that encode it: none (ruleeditor, ruleescapematrix, ruleendsmatrix, hiddenalphaeditormatrix run as before).

## States (the matrix)
A menu up or not and where you type; what's typed as a row to follow is picked.
Test: Tools/offline/rulemenuescapematrix.lua forever
Test: Tools/offline/rulemenuescapematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| rule-menu | act=escape-menu with=rule | menu=up editor=closed | menu=closed editor=up |
| rule-menu | act=escape-menu with=neither | menu=up editor=closed | menu=closed editor=up |
| rule-menu | act=escape-menu with=find | menu=up editor=up | menu=closed editor=up |
| rule-menu | act=follow with=half | rule=combat and follows=mainbar editor=closed | rule=combat and calm follows=mainbar editor=closed |
| rule-menu | act=follow with=nothing | rule= follows=mainbar editor=closed | rule=nil follows=mainbar editor=closed |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only while the editor's open. Not proven offline: the real menu and keyboard (the calls read in the game's source, Forever).

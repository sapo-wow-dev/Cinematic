# Totem timers: their own Show in row, following the Player frame to start (fix card)
Fix: the totem timers (TotemFrame) were listed in the Totem bar's row, but they sit in the player frame, so that row did nothing for them; they get a row of their own under Unit Frames
Found by: player case (the split asked for 2026-12-12), and card 2026-12-12-section-gate-shared-groups.md's "Not fixed here"
Code: Frames.lua: ns.COMBAT_SHOW, ROW_SECTIONS, HOVER_EXTRA_ROWS, ROW_FALLBACK, ns.FOLLOW_DEFAULTS, ns.RowLeader, ns.SetRowLeader, ns.FollowKey, ns.TotemTimersApart, ns.TotemTimersDetach, ns.StartTotemTimers, ns.DetachWhileFading, SyncSwitches, ns.RowFadesFrames; UI/GridRows.lua: Leader, SetLeader, KeepFollowers, GridTable's choices; Profiles/ProfileModules.lua: EveryRow
Clients: both
Base: 55788ef4

## Before / after
- Before: the timers came and went with the player frame whatever the Totem bar's row said. Where an addon puts them on a spot of their own (DaylightUI), the Totem bar's row decided.
- After: a Totem timers row under Unit Frames, after the Pet frame. It follows the row that decided before (the Player frame, or with DaylightUI the Totem bar), so nothing looks different, until it's given settings of its own in its editor (Follow a row > None); then they fade apart from the portrait.

## Who relies on the old behavior
(`python -I Tools/audit.py refs TotemFrame totemtimers rowFollow FollowKey ROW_FALLBACK`.)
- Players: nothing is saved for the row till it's edited, so live settings, saved profiles, reset points, backups and codes from before need no carrying over. Its own settings are db.rowFollow.totemtimers = false, kept and shared like any Follow.
- Other features: the Mouseover groups had the key totemtimers already (the same member, now from the row). A row's key (Keybinds): totemtimers goes with the row it follows. Opacity while hidden: offered only once they're apart. The built-in profiles say nothing of it (EveryRow leaves it out), so their settings are the same.
- Other addons: EllesmereUI and FlareUI hold the timers in frames of their own that fade by their own rows: those still decide, whatever the timers' row says. DaylightUI: above.
- Tests that encode it: none changed.

## States (the matrix)
The Player frame's row (off, ticked, ruled, an opacity, hidden by its key, up for health not full), the Totem bar's, each section's Show in off, CineMode; the timers' row following or with each kind of setting of its own, set before or during CineMode; another addon holding them, loose or in a frame that fades. Outcome: the alpha drawn, through the parents.
Settings from before, codes, the editor and the built-in profiles: Tools/offline/totemtimersrow.lua.
Test: Tools/offline/totemtimersmatrix.lua forever
Test: Tools/offline/totemtimersmatrix.lua retail

## Meant to change
(timers=... below is the row with settings of its own: no player has those yet.)
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| totem-timers | frame=timers player=off bar=key section=unitsOff cine=on | gone | up |
| totem-timers | frame=timers player=floor bar=key section=unitsOff cine=on | 0.50 | up |
| totem-timers-own | player=off timers=ticked section=on | gone | up |
| totem-timers-own | player=off timers=rule section=on | gone | up |
| totem-timers-own | player=off timers=followBar section=on | gone | up |
| totem-timers-own | player=off timers=floor section=on | gone | 0.50 |
| totem-timers-own | player=off timers=key section=unitsOff | up | gone |
| totem-timers-own | player=ticked timers=offTick section=on | up | gone |
| totem-timers-own | player=ticked timers=never section=on | up | gone |
| totem-timers-own | player=ticked timers=floor section=on | up | 0.50 |
| totem-timers-own | player=ticked timers=key | up | gone |
| totem-timers-own | player=health timers=unset section=on | up | gone |
| totem-timers-own | player=health timers=offTick section=on | up | gone |
| totem-timers-own | player=health timers=never section=on | up | gone |
| totem-timers-own | player=health timers=floor section=on | up | 0.50 |
| totem-timers-own | player=health timers=key | up | gone |
| totem-timers-parent | holder=loose bar=off timers=ownTicked | gone | up |
| totem-timers-parent | holder=loose bar=ticked timers=ownOff | up | gone |
| totem-timers-parent | holder=loose bar=rule timers=ownOff | up | gone |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/addon-kit/rulewalk-forever.txt, rulewalk-retail.txt | 6 ticks | no totemtimers row | its CELL line added, every other line the same | the user, 2026-12-12: "Yes, add it" |

## Risk
low: nothing a player sees changes till the row's edited, but for one: with Unit Frames' Show in off and the Totem bar hidden by its key, the player frame is no longer faded along with it.
Performance: a pass reads one table more to see whether the row went its own way (SyncSwitches), and ns.FollowKey one more for a row that follows none; a few GetParent each time the frames are listed (every few seconds). No garbage.
Proven in game on Forever: both ways apart and together (Tools/tests/totemtimers.md run 1, its shots). Not on retail in game.

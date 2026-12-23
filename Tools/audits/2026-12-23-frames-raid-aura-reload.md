# Frames: a /reload lets the raid aura switches go first (fix card)
Fix: on WoW Forever, a /reload with the raid frames' Buffs row faded in a group (our raidFramesDisplayBuffs 0) had the next login throw Blizzard_PrivateAurasUI errors (line 408 "debuffs" nil) every time.
Found by: player case (the user, 2026-12-23: every typed /reload in a group), runs qdd2a and qddf7
Code: Frames.lua: auraStandIns.Apply (not while reloading), ns.RaidAuraReload (new) hooked on C_UI.Reload
Clients: forever (the stand-in only exists there)
Base: 5c81cb7b

## Before / after
- Before: reloading in a group with the Buffs row faded: the setting stayed 0 until PLAYER_LOGOUT's let-go wrote 1 back in the middle of the teardown (the game rebuilds its raid frames on each switch). Next login: 2 to 5 errors from Blizzard_PrivateAurasUI, the party frames' private auras possibly broken (known error privateaurasui-container-not-initialized).
- After: the reload call lets the switches go at once, out of a fight, before the logout begins; the next login is clean (runs qdd2a arm 2 and qddf7 arm 2: let go a second before, 0 errors). Logging out, quitting and a reload in a fight are as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs RaidAuraReload C_UI.Reload auraStandIns raidFramesDisplayBuffs LetGoForLogout`, every hit read.)
- Players: only Forever, only with the Buffs/Debuffs rows faded in a group (CineMode on). The setting is back at 1 a moment sooner than before (at the reload call, not at the logout), the same value the logout wrote anyway; raid frame buffs show again only after the reload, as before.
- Other features: Core.lua's PLAYER_LOGOUT let-go and Effects.lua's give-backs find the sets already off and do nothing for them (ns.ApplyCVarSet returns when the state is as asked). The group watch's Apply keeps them off after the reload call (the flag auraStandIns.reloading), so a fade tick between the call and the logout can't switch them on again.
- Other addons: none (Support/ has no hit). Welcome.lua already hooks C_UI.Reload the same way (memory edit-mode-new-layout-reload).
- Tests that encode it: Tools/offline/raidaurasmatrix.lua (fight and pull cells: no reload in them), Tools/audits/2026-12-12-logout-lets-go.md (the logout path is unchanged), Tools/tests/privateauras.md (runs 7 and 8).

## States (the matrix)
The world before the exit (the Buffs row held at 0 in a group, or free at 1), in a fight or not, the exit (a reload call, or a plain logout that has none).
Test: Tools/offline/raidaurareloadmatrix.lua forever
Test: Tools/offline/raidaurareloadmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| raid-aura-reload | client=forever world=held fight=no exit=reload | before=0 after=1 | before=1 after=1 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Forever only, a faded Buffs/Debuffs row in a group, once per reload. Pinned offline: the setting right after the reload call, a reload in a fight (left at 0 as before: a secure switch waits one out), a plain logout (let-go at PLAYER_LOGOUT as before), free settings untouched. Proven in game (runs q32cc, qf423, Forever 71619, party of 2): the hook runs before the logout, the setting goes 0 -> 1 at the reload call, and the next login has 0 errors in all four arms (ON, sets let go before, CineMode off with the sets forced on, ON again), Buffs 1 at every login. Not proven: a typed /reload by the player (same macro as the kit's button, so expected the same); a player whose Buffs was already left at 0 by an old exit stays at 0, because that 0 is saved as theirs (they turn Display Buffs back on; not migrated, since we can't tell it from their choice); the logout write as the cause is likely, not shown by a direct probe.

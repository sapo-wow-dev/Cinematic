# Tick pips for DoTs and HoTs (plan, 2026-12-03)

The author's idea: on a DoT or HoT, **pips = ticks left**, the **number = seconds to the next tick** (today the number is
the whole aura's time left). Proof on the Cooldown Manager first, then nameplates and unit frames.

## What's checked (not guesses)

- Pips and numbers draw on the CDM's real icons in fights: the Cooldown + DoT looks (UI/CooldownBoth.lua, ledger
  Tools/tests/cdm-both.md runs 3-6). Alpha from a step curve, SetText of a secret number, StatusBars all work.
- In a fight every aura read errors on Forever (GetAuraDuration, GetAuraDataByIndex: memory forever-fight-aura-apis);
  the CDM icon's own times are secret but drive a StatusBar (rule forever.cdm.dot-time-from-icon-fields).
- No game API gives a DoT's tick period (Forever API docs: nothing for period/tick/interval in the spell or aura
  docs). The CDM's icon on/off is plain in fights (`type(icon.auraInstanceID)`).
- **Each tick is seen, plain:** a target hit (UNIT_COMBAT, school plain) with a line of yours (COMBAT_LOG_MESSAGE,
  "My actions") in the same instant (rule forever.combatlog.player-swing-with-line). From the fight tapes in
  Tools/offline/fixtures/combattext-fights (Forever, druid 27 / warlock 11 / hunter):

  | DoT | cast | ticks (s after cast) | gap |
  |-----|------|----------------------|-----|
  | Moonfire 8926 (q6dce) | 2.642 (+ direct hit) | 3.008, 6.000, 9.021 | 3.0 |
  | Moonfire (q2c57) | 12.420 | 2.915, 5.929, 9.009 | 3.0-3.08 |
  | Corruption 172 (q6b07) | 5.347 | 3.038, 5.979, 8.967 | 3.0 |
  | Bane of Agony 980 (q6b07) | 3.418 | ticks at 5.347, 7.402, 9.398, 11.326, 13.360 | 2.0 |
  | Immolate 707 (qbeda) | 6.680 (+ direct hit) | 2.924, 5.945, 9.022 | 3.0 |
  | Serpent Sting 1978 (qe230) | 3.957 | 3.889, 6.892 | 3.0 |

  The first tick comes one period after the cast (Serpent Sting's 3.9 s: cause not known); ticks jitter about +-0.08 s. Corruption and Bane of Agony are both
  Shadow (school 32) on one mob and are told apart by phase alone (3 s vs 2 s series).
- Forever has spell ranks (Moonfire 8926, Demon Skin, Bane of Agony): its DoT rules may be older than retail's.

## Run q07e0 (2026-12-03, druid 31): rule forever.ticks.hot-timing-and-haste

- A HoT's ticks: HEAL on you + a line in the same instant. Regrowth 21 s = 7 ticks 3.0 s apart, the last AT the
  aura's end (no partial tick): ticks = length / gap.
- Haste reads are secret in fights (plain out: UnitSpellHaste 15); at 15 the gap stayed 3.0 s.
- Run q6700 (rule forever.ticks.recast-restarts): a HoT recast restarts it whole (new full length from the recast,
  the tick clock from the recast, all ticks again). Rejuvenation 12 s = 4 ticks, the last at its end. A target CDM
  icon goes off at a target change too, so the clock is kept per target GUID, not per icon.
- Run q2f97: a DoT the same. Moonfire recast 4 s in: ticks 2.9 / 6.0 / 8.9 / 12.0 s after the recast, none at the
  old phase, its icon off at recast + 12 s, 32 ms after the last tick. **Probe done in 3 runs.**
- Also seen: with CombatTextStyle.lua not loading, 0 combat log lines came. Blizzard turns the lines off as its
  combat log tab hides, and only Combat Text Style turns them back on (KeepLog). Ticks needs its own keeper.

## The rules the build stands on (Forever)

- ticks per cast = length / gap; the first tick one gap after the cast, the last at the end, no partial tick
- a recast restarts everything: full length and full tick count from the recast
- the gap: 3 s for every DoT/HoT seen except Bane of Agony (2 s); haste 15 didn't change it; haste unreadable in
  fights. So the gap is **learned** from ticks (first gap seen, saved per spell), with 3 s until one is seen
- the length: the spell's description ("over 12 sec"), checked against the aura out of a fight when it reads plain
- a tick = a hit on the mob (or heal on you) with one of your lines in the same instant (UNIT_COMBAT + line)
- the icon follows your target: the clock is kept per mob GUID + spell, the icon shows the target's

## Build (on the author's OK)

1. UI/CooldownTicks.lua: the clock (cast -> record {start, gap, ticks}; recast restarts; learned gap from the first
   two ticks; drops at the end), the line keeper (shared with Combat Text Style's KeepLog, moved to one helper).
2. Drawing on the CDM icon whose spell has a clock for the current target: pips (ticks left) along the icon's
   edge, the number = next tick - now (one decimal under 3 s? to ask) in place of the game's countdown text.
3. The grid's Look view: a Ticks column (header row = tab default, rows override; a row shows its control once
   the spell has a description with "over N sec"). Default off. Hidden on retail.
4. Tests: Tools/offline/cdmticks.lua replays the three tapes (q07e0, q6700, q2f97) through the clock: every tick
   predicted within 0.15 s, pips right at each moment; then one `cdmboth` built step in game (Moonfire, a shot).

## Not known yet (the probe, `/cine debug cdmboth ticks`)

1. A recast mid-DoT: does the next tick keep its time, or restart from the recast? Does the tick count reset?
2. The last tick against the aura's end: a partial last tick, a tick exactly at the end, or none?
3. Haste: UnitSpellHaste / GetHaste plain or secret in a fight, and whether it shortens the gap (a low-level
   character may have ~0 haste: then this stays open until a hasted character runs it).
4. A HoT's ticks: a heal on you with a line, same timing rules (out of a fight the aura reads plain: duration,
   expirationTime, timeMod, carry-over).
5. The CDM icon's fields on apply and on a recast (aura id, start, length: plain out of a fight, secret in).
6. Talents that change ticks: only seen by learning (below), never from a table.

## Design (to settle after the probe)

**A tick clock of our own, from plain events.** Per (target GUID, spell):
- cast (UNIT_SPELLCAST_SUCCEEDED, plain id) starts it; each of your lined hits in the DoT's school one period +-0.25 s
  after the last tick is its tick (same-school DoTs by phase);
- period and ticks per cast are **learned** per spell per character from what the ticks do (haste, talents and ranks
  come out of the measurement, nothing assumed), saved, and relearned when a run disagrees;
- the icon going off (plain) ends it; a recast follows whatever the probe shows in Q1.

**Drawing on the CDM icon:** pips (ticks left, plain alpha, set on each tick only) and the number (next tick - now,
plain, set at 10 a second, only when its tenth changes). The game's own swipe stays as the whole aura's time.

**Clients:** Forever (its lines come). Retail's log is restricted (no lines, rule retail.combatlog.restricted): no way
to tell your tick from another player's, so the control is hidden there unless a probe finds another signal.

**Later:** nameplates (the same clock keyed by plate GUID; UNIT_COMBAT per plate), unit frames (HoTs: heals with a
line on party/raid units).

**Performance:** no aura API in fights, no per-frame scans: work per tick event (a few per second), the number at
10 Hz per shown DoT icon, no garbage per tick (records reused per GUID+spell).

**Where it goes (the author, 2026-12-03):** the CDM page's grid, **Look** view, as a new column beside Numbers / Ring /
Amount (Buffs tab: Immolate, Bane of Agony, Corruption... are tracked there). Per row: the header row sets the tab's
default, each DoT/HoT row can override it. A spell's control shows when its description says "over N
sec" (Moonfire, Corruption, Rejuvenation...); Demon Skin or Perception get none (hide unclickable). Hidden on retail (no lines).

**Size:** big (a session for the CDM; nameplates and unit frames each a session after).

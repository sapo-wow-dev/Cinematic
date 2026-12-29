# Buff running out: a time for each buff, and a gray icon when it's missing (plan)

Status: PLANNED 2026-12-29, both parts and the mock OK'd by the user ("Build both"). Probe q233b passed. BUILT and committed 2026-12-29; passed in game on Forever (qbb54, q49c6). Mock: Tools/buff-own-times-mock.src.html (+ -build.py). Ledger: Tools/tests/buff-ending.md.
Asked by: Papyrus, Discord (part 1: "choose under which duration it shows"); the user (part 2: "show even when there is no
buff ... a grayed out icon ... at the end of buffs").

## What the player gets

Buffs & Debuffs > Buff running out > Always: click a buff's chip, two lines open under the list, for that buff only:

| Line | What it does | To start |
|------|--------------|----------|
| When under | Default, 5 sec to 5 min (stops: 5 10 15 20 30 45 60 90 120 180 240 300) | Default: as today, the page's time, half the buff's own at most |
| When missing | a gray icon after your last buff while you don't have it | off |

- The chip says its own time ("Power Word: Shield 15 sec"); on Default just the name.
- A time of its own is used as picked, no half-time cap: 30 sec on a 30 second shield keeps it up the whole time.
- Adding a buff closes the add box and opens its two lines. Always starts with the box closed, as Never does.
- On Always only the x takes a buff off; the name opens it.
- Always suggests every buff on you with a timer, long ones too: today it leaves out those that count by their length, and
  those (Mark of the Wild) are the ones most wanted for When missing.

## When the gray icon shows

- In CineMode, out of a fight, not on a flight, not dead. It brings the buffs up by itself, alone, as a buff running out does.
- With the whole row up (pointed at): after the last buff.
- In a fight: gone. The game keeps your buffs secret there (rule forever.auras.fight-apis-error), so "missing" can't be
  known. Back once they're read again after it (0.5 s). While they can't be read, never gray: no false reminder.
- Anyone's cast counts, any rank (by name). Its group version counts too (Prayer of Fortitude for Power Word: Fortitude):
  the list the Cooldown Manager's Missing already uses, ns.CooldownBuffAlternatives.
- Weapon oils and stones: no When missing, they have no name to ask for.
- Its picture: the spell's by name, else the one kept from when the buff was last seen on you. Neither: no icon till it's
  been on you once.

## Build

1. `Core.lua`: `buffEndingOwn = {}`: [name in small letters, or spell ID] = { under = seconds, missing = true, icon = picture }.
   Nothing kept for a buff on Default with missing off; taken off Always, its entry goes. Empty for everyone, so nothing
   changes for existing players and no migration is needed. Profiles\Share.lua: check a table setting goes through.
2. `UI/BuffEnding.lua`: Work() takes the buff's own `under` before the default. Presence: which wanted names are on you,
   from the same reads (Track also has to note the ones with no timer). state.missing: a kept list of pictures.
3. `Frames.lua`: state.up also when something is missing; ShowOnlyNewBuffs draws the missing ones in the next empty places
   (BuffFrame.auraFrames[shown + 1...], after the copies with Close the gaps on). Our own frames, gray
   (SetDesaturated) and paler; the game's icons aren't touched or moved.
4. `UI/ShowPages.lua`, `UI/ShowKit.lua`: the chip with a name that opens and an x that removes; the two lines under it.
5. `UI/ShowScenes.lua`: the preview shows the open buff's icon, gray for When missing. `UI/Why.lua`: "Missing: <name>".
6. Offline: buffending.lua (own time, presence, alternatives, secret = never gray), showpagesmatrix.lua part 7 (clicks).
   Then upgrade-check, Menu Lab (forever, retail, --menu-changed), one confirm run.

## Cost

Off or nothing picked: nothing more. On: the presence is worked out only when your buffs change, from reads already made;
a few frames made once and reused. Nothing per frame but the fade.

## Settled without the game

- Empty places: BuffFrame lays out all 32 of its icons, hidden ones too (only DebuffFrame sets doNotAnchorDisabledFrames), so
  the next hidden one is already standing in the next place, any Edit Mode direction, wrap or size. (BuffFrame.lua,
  Forever export: AuraContainerMixin:UpdateGridLayout.)
- The buff frame stays shown with no buffs on you (AuraFrameEditModeMixin:ShouldBeShown).
- Our own icons over the row draw in and out of fights (ns.MirrorBuffs, in use).

## The probe (Q9 to Q12 in the ledger)

Hands off, `/cine debug buffending missing`. Q9: the next hidden icon's place reads plain and right. Q10: a gray icon there
looks right (shot). Q11: a spell's picture by name: known, not known by this class, made up. Q12: names and pictures of
all your buffs, the ones with no timer too, read plain.
Q9 no -> place it ourselves from the last shown icon and the container's isHorizontal / addIconsTo... fields (logged too).
Q11 no for spells you don't know -> the kept picture (planned already).

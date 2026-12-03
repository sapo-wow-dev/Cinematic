# Recording the scenarios

**Ask the bench first** (2026-12-02): `python -I Tools/sim/ask.py "<question>"`
says which recording answers it, or which one is missing. A missing one is one
run of `/cine debug simhere` (queued: `python -I Tools/testqueue.py add simhere
--session "<name>" --note "situation: ..."`): anywhere, hands off after Ready,
a minute recorded and profiled (half as you are, half with the test turning
the camera in short bursts), saved as a new minute with its situation in the
header. Then `python -I Tools/sim/convert.py --calibration`. What the bench
plays and doesn't: Tools/sim/coverage.md. The `/simrec` way below is the
recorder addon alone, without Cinematic.

How to record the five scenarios for the replay bench, with CinematicRecorder
(`Tools/sim/recorder`, typed `/simrec` commands). Forever first.

## Before you start (once)

1. At the character select screen, open **AddOns** and untick everything
   except **CinematicRecorder**, CinematicDev included. The recording should
   be the game alone; one made with other addons loaded is flagged and has to
   be forced through.
2. Log in on the character you play.

## Each recording

1. Get to the place, **out of a fight** (it won't start in one).
2. Start it:

   ```
   /simrec start city-still
   ```

   The game's settings switch to Cinematic's for the recording (friendly
   player plates on, soft targeting on and so on). That's expected; they go
   back when you stop. While it records, a red **REC &lt;name&gt; (forever) 0:42 / 1:00**
   sits at the top of the screen, counting up to that scenario's length; at
   the length it turns green and says **done: /simrec stop**. It goes at the
   stop. (`/simrec status` says it in chat too.)
3. Play the scenario for its length (table below).
4. Stop it, before any /reload or logout. (Since 2026-12-01 a /reload
   mid-recording keeps it up to there, marked cut off; a game session
   started before that change still throws it away.)

   ```
   /simrec stop
   ```

   It says how long it was and how many events, and your settings go back.

## What to record

| Name (after `start`) | Where and what | How long |
|---|---|---|
| `city-still` | A busy capital (Stormwind is fine). Stand still among players and NPCs | 60 s |
| `city-walk` | Same city: walk through the busy streets | 60 s |
| `quest-solo` | Open-world questing: walk to mobs and fight a few, solo | 2 min |
| `flight` | Get on a flight path or a flying mount and cross a zone | 90 s |
| `dungeon-pull` | In a group in a dungeon: one pull, start to finish (skip it if you can't group) | 60 s |

A recording stops by itself at 5 minutes, so these are well under the limit.

### Done so far (Forever unless said)

- city-still, city-walk, quest-solo, flight: recorded 2026-12-01.
- dungeon-pull: on **retail** (2026-12-01, Windrunner Spire, a follower
  dungeon); the Forever one later, once there's a group.

### Retail

The recorder is linked into retail's AddOns folder too (`install.py retail`).
Same steps, CinematicRecorder ticked alone. A retail recording is its own
scenario: the sign says `(retail)`, its header says `client = retail`, and
the converter writes `<name>-retail.lua`, apart from Forever's. Not tested on
retail yet: if `/simrec status` shows the event count staying at 0 while
recording, stop and say so. The replay bench knows less about retail (no
retail API docs or settings list on this PC yet).

Optional, during a recording: mark a moment (it shows in the recording):

```
/simrec mark pull starts
```

## At the end

1. Check what's saved:

   ```
   /simrec list
   ```

2. **/reload once.** That's when the game writes them to disk.
3. Tick CinematicDev back on at character select, then say so. They get
   converted (`python -I Tools/sim/convert.py`: names and chat hidden) and
   played through the replay bench.

## Other commands

- `/simrec status`: recording or not, how long, how many events
- `/simrec delete <name>`: drop a saved recording (to redo one)

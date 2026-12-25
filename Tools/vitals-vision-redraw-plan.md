# Vitals Vision: new art, themes and menu

Status: built 2026-12-24, not committed. The user's OK: "Build it, Auto too": players on Auto get the new looks, their own
changes stay. Left: the game run (`/cine debug vitalsredraw`), the What's new entry, the commit.

- Art: `Media/make_lowhealth_edges.py`. Stills on both clients: `Tools/vitals-lab/lab.py` (`out/` isn't committed: it
  holds Blizzard's art read from screenshots); `out/before` = the old art, `out/approved` = the look the user OK'd.
- Players' saves: `ns.LOW_HEALTH_VERSION`, `Tools/offline/vitalsredrawmatrix.lua`. Portals unchanged: `teleportcolors.lua`.
- The page: `ns.CreateVitalsVisionPanel`; `Tools/offline/vitalspage.lua`, `vitalsredrawkit.lua`.
- Menu mock: `Tools/vitals-vision-menu-mock.html` (built by `-build.py` from `.src.html`).

## Art

| Old | New | Why |
|---|---|---|
| Soak | Seep | A thin bright outline round the screen |
| Smoke | Shroud | A comb-like step at the top; dark themes vanish in a dungeon |
| Glow | Halo | Lightens the edges: fog, not danger |
| Rime | Hoar | Speckle and a drawn line |
| Fur | Pelt | Tiny drawn hairs, hardly seen |
| Bolt, Heat | Bolt2, Heat (same name) | A fat zigzag; a comb of waves |

New names, so players' own themes and Teleport Vision (Ring, Swirl, Vortex, Mote, GlowGlow) keep the old files.
Swirl, Vortex, Mote, Gas and Star stay. Unused Leaves and Wind can go; Frost is still read for old player themes.

## Themes

Feral gets its own key, `prowl`. Named changes: claws, thorns, ward, lonewolf, feathers, frost, eclipse, bear. The other
themes take the new art, stronger; the dark smoke ones get a light. On Forever the tinted red edge goes down to 30%.
Vortex: smoke only. Abyss, Dungeon portal and the game-effect themes: unchanged.

## Menu

A picture (the eye plays a fall), one card: Theme (Theme, Strength, Reach, Heartbeat, Flash on big hits, Sound), Health,
Mana, Breath (Starts, Full; Mana and Breath their Look and Strength). `+ More`: Show in, Strength out of combat, How
fast, Big hits, Mana's and Breath's dark edges, the game's flash setting, Edit theme (the Style page, as now).
The picture shows what the open row is about. No setting is dropped; every key and value stays.

## When building

1. `PORTAL_COLORS` gets `prowl` (Feral's orange, out of `CLASS_PORTAL_COLORS`) and today's glow of every theme whose
   glow changes, so no portal changes.
2. Feral on Auto moves from claws to prowl; a player who picked Claws by hand keeps Claws.
3. Existing players: per the user's answer. Settings they changed themselves stay theirs.
4. New textures in `Media/make_lowhealth.py` and the edge list; EDGES names for players' own themes.
5. Gallery and live demo updated. Offline checks: `upgrade-check.py`, both Menu Lab builds and `--menu-changed`,
   `rulewalk.py`. One game run: each new edge, day and dungeon, both clients.

Performance: the same number of layers; a dark body more on light themes and a glow more on smoke themes, one texture each.
No new loop. Textures: about 2.4 MB new, less what can go.

## To decide

Whether the changed looks reach existing players on Auto, or only new installs.

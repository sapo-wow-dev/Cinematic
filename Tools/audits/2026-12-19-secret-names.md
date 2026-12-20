# Audit: secret frame names (2026-12-19, after B103)

Findings and plan for review. No code changed by this audit.

## What can be secret

From the Forever API docs in the game's own export:

- `GetDebugName`: `ConstSecretAccessor = true`.
- `GetName`: `SecretReturnsForAspect = { ObjectName }`.

Comparing a secret, using it as a table key or calling `name:find` errors in our code. `type()` still
says "string", so a type check is no guard. `ns.Reachable` answers "forbidden", not "secret name".

Not known: which frames answer secret in normal play. The one proof is Gatsu's log (one detached part,
`GetDebugName`). Everything below is "would error if the answer is secret", not "has errored".

## Findings

Scope: a crude text scan found 183 name reads with no guard nearby in 56 shipped files. Most are our own
frames, the game's named frames, debug commands or plain truthiness tests. The ones below were read.

| # | Where | Runs | Reads names of | Errors on |
|---|---|---|---|---|
| N1 | Frames.lua ~1665, the frame scan | repeatedly, in play | every UIParent child, any addon | `name:find`, table key |
| N2 | Frames.lua ~1726-1743, known-addon patterns | same scan | children of UIParent or a known parent | `name:find` |
| N3 | Frames.lua:1226 `AddFrame` | each frame taken | any frame the scans or Smart Find hand it | table key |
| N4 | Camera/ShoulderCam.lua:3854 `aim.OverWorld` | each mouse click used by the camera | whatever is under the mouse | `name:find` |
| N5 | FrameGuess.lua:706, 722 and `Collect` | Smart Find, /cine find scans | any frame | compare, table key |
| N6 | Style/RaidStyle.lua:98 `GroupOf` | per raid-style frame styled | compact frames (game or addon) | `name:find` |
| N7 | Support/DBM.lua:25 | scan | another addon's child | `name:find` |

Lower (user-triggered or our own frames, not fixed unless cheap): UI/Why.lua `Consider`, the add-mode
picker (Frames.lua ~18968), Effects.lua:1205/1211 and Diagnostics prints (joining text, not comparing).

Not read: the rest of the 183. Step 2 below lists them by machine, so they get read once.

## Why we missed it

1. **The knowledge existed and stayed in one place.** a88f0af2 (2026-12-14) added a secret-name guard to
   `ns.FrameName` (Checks.lua), which loads before FadeDetached.lua. FadeDetached and FrameCensus kept
   their own `NameOf` copies, and nobody swept for copies.
2. **The secret review never listed names.** Tools/secret-guard-review.md counts text, geometry, alpha,
   unit ids and auras. Name reads are not one of its sources.
3. **The lint only knows two shapes.** secretlint.py checks event unit arguments and stored
   `GetText`/`GetAlpha`. A name read matches neither.
4. **No rule or known error to find.** Tools/engine/rules and Tools/errors have nothing on secret frame
   names, so `known.py` had nothing to say when new code read one.
5. **Offline has no secrets unless a test makes them** (wow.lua: `issecretvalue = nil`), and plain Lua
   cannot make `~=` against a string fail (secretstandin.lua's own limit). gryphons.lua covered a secret
   stack and a secret `IsIgnoringParentAlpha`, not a secret name.
6. **One bad part stops everything.** Five errors in 3 s suspend the whole addon, so a cosmetic read in a
   log line became "CineMode is broken".

## Plan

Each step its own commit. Steps 3 and 4 follow the audit kit (card and matrix).

1. **One safe reader.** `ns.Name(object)` and `ns.DebugName(object)` in Checks.lua return a plain string
   or nil. `ns.FrameName`, FadeDetached's `NameOf` and FrameCensus's `NameOf` use them.
2. **Lint rule "name"** in secretlint.py (already in the pre-commit hook):
   - `GetDebugName` outside the helpers is refused in shipped code (certain to catch).
   - `GetName` followed by a compare, key or `:find` with no guard is counted per file against the
     baseline, which only goes down (a ratchet, since our own frames are safe).
   - Proof: it must fail on FadeDetached.lua as it was before 7504e428, and pass now.
   - `--list` gives the full list to read, closing the "not read" gap above.
3. **Fix N1-N3** (highest exposure). Secret name = skip the frame: it is left as the game or its addon
   drew it. Matrix: plain names behave as now, a secret name goes from error to skipped.
4. **Fix N4-N7** the same way.
5. **Record it** so it is found next time: an engine rule `forever.frame.name-secret` (tested status:
   one player log plus the API docs) and a Tools/errors entry matching this error text.
6. **One line in the error skill:** fixing a secret error means searching for every other read of that
   same call, and adding it to the lint if the lint would not have caught it.
7. **One in-game probe** (/test): in a fight with EllesmereUI, walk all frames and log which answer a
   secret `GetName` or `GetDebugName`, and whose. It tells whether N1-N7 can really happen here. MiniAuras
   would need installing to match Gatsu's setup. It does not block steps 1-6.

## Your call, not in the plan

Should an error in a cosmetic path (a log line, one part's walk) stop only that feature instead of the
whole addon? It limits the damage of the next unknown secret. It changes how the safety stop behaves and
needs its own design, so it is not included above.

## Performance

- Helpers: one `issecretvalue` call per name read, no garbage. The frame scan reads one name per child,
  so the added cost is that many C calls per scan; measured with Tools/perf in step 3.
- Lint: offline only, under a second. Nothing in game.

## Step 7 result (2026-12-20, run qb3e2)

Secret GetDebugName is common on parts (111 out of a fight, 21 in one), including Blizzard's own aura,
nameplate and combat text frames; GetName was secret on none. No error with CineMode on.
So FadeDetached's fix was needed, and N1-N3's guards are caution only. Details: Tools/tests/secret-names.md.

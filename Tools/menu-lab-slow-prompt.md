# Prompt: find why the Menu Lab is slow

Paste this into a fresh session.

---

The Menu Lab (`python Tools/style-lab/build.py forever --menu`) used to take about 15 s (memory: menu-lab, 2026-12-06). On 2026-12-18 it did not finish:

- In the main checkout it ran 52 min (2,726 CPU-seconds in its `Tools/offline/run.py Tools/style-lab/menu_dump.lua forever ...` child) and printed nothing, until I stopped it.
- In a clean worktree of commit `5aef5dd8` (before the hub-card column change `42527f05`), it hit a 10-minute `timeout` and printed `menu-lab-forever:` then `menu_dump.lua failed`.

So the slowness is not from `42527f05`. Other sessions' Python jobs were not running during the second try. Nothing else is known: the cause is not known, and no page or tab has been named.

Your job: find the cause, with checked facts only (see the "Never assume" rule: guesses go in a "not known" list).

1. Read `Tools/style-lab/build.py` (the `--menu` path) and `Tools/style-lab/menu_dump.lua`. Find how it walks pages and tabs (`ns.OpenOptions`, tab clicks, `ns.PageLayoutFindings`).
2. Add a timing line per page and per tab (a temporary print of `os.clock` or the harness's fine clock, `CINE_CLOCK`, before and after each one), flushed at once, and run it with a hard cap of 3 minutes (`timeout 180`). The first page or tab whose time grows without end, or whose time is far above the rest, is the lead. Run one copy at a time (see "No runaway checks").
3. For that page or tab, find the loop or the repeated work: what it calls, how often, and what changed there since 2026-12-06 (`git log --since=2026-12-06 -- <files>`). Bisect with `git worktree add --detach <scratch>\wt <commit>` if the date it broke is not clear; remove the worktree after.
4. Say what it is, how much time it costs on the page, and the fix. Fix it only after my OK, unless it is in `Tools/` only (the lab itself) and does not change the addon.
5. When fixed: the full `--menu` run finishes in under a minute, and add a guard so a slow page names itself (a per-page time cap in `menu_dump.lua` that fails the run with the page's name instead of hanging).

Start the run in the background, report the first timing lines before any wait over 5 minutes, and end with a "Performance:" line.

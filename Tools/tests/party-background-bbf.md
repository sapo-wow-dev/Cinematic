# Ledger: grey box under hidden party frames (Papyrus, 2026-12-11)

Report: a dark box where a party frame is, with the Players (Joueurs) row hidden.
His /fstack listed CompactPartyFrameMember2 with its Background, HealthBar,
SelectionHighlight and TempMaxHealthLoss. The archived session "Clarification
needed" found BetterBlizzFrames' "Change Party Frame Alpha" with its solid
background (both on by default): it makes each member's `background` ignore
its frame's alpha and sets it to 1 at every range update
(BetterBlizzFrames.lua:2786).

Our side: party tiles are group raidplayers, so they skip FadeDetached
(Frames.lua:2444) and only FadeLooseParts (Frames.lua:376) fades their
detached parts. It finds them once per frame and sets them to 0 when we
fade, with no hook on their own SetAlpha.

Test: Dev/DetachedFadeTest.lua, steps bbfon (solo with BetterBlizzFrames),
bbfhide, bbfback.

## Runs
- q09e1 (Forever): all skip. BetterBlizzFrames was off for the druid; I checked it was installed, not that it was loaded.
- qdc6a (Forever): all skip. I turned it on for the character only, which doesn't load on Forever (engine rule forever.addons.enable-no-character).
- q4fa0 (Forever): solo loaded it. Read before the error:
  - each background ignores its frame: true, read plainly (not secret), so "the answer reads secret" is ruled out;
  - each background is in FadeLooseParts' list, with cinematicAlpha 1 (its own alpha read secret, taken as 1), entry alpha 0;
  - a background's GetAlpha and each member frame's GetAlpha read secret on Forever;
  - then a test bug: a Texture has no GetEffectiveAlpha on Forever (DetachedFadeTest.lua:420), so the run stopped before its verdicts.

- q911d (Forever): clean run. Hooks: hiding set each member frame and background to 0 (x5 each), nothing set them up in 3 s hidden; its range update then set each background to 1 and each frame by SetAlphaFromBoolean, and nothing of ours set either down again (1 s on, and till the row came back). Its one shot (2 s after the update) showed no box and no party frames anywhere I could find: calls and screen disagree. Not taken: a shot with the frames up first (where to look), one right at the update. Party1 (Grimmar) went offline during it.
- Run 5 adds: each member's place on screen and the frames over it with their alpha, a shot with the frames up before hiding, one right after the update.

- qb022 (Forever): 4 PASS. Party frames are top left (Member1 left 24 bottom 995, Member2 bottom 951, 98x44; CompactPartyFrame, PartyFrame, UIParent all at alpha 1). This time something of ours set each background and frame down again within 2 s of its update (0 x4). Shots: frames up before hiding; nothing at that spot right after its update (taken 2 s later, the shot's pacing) or 4 s later.
- q911d's shot looked at again at the right spot (top left): nothing there either, though its hooks said the background was last set to 1 and the frame last set by SetAlphaFromBoolean. So "last set up" doesn't mean on screen on Forever, and q911d's FAIL was the test's judgment, not a box. The test must judge by the shot, not by the last SetAlpha.
- Result: the box is NOT reproduced here (2-person party in the open world, BetterBlizzFrames alone with Cinematic, Forever, enUS). Papyrus's setup differs: WeakAuras and other addons, frFR, Member2 alone, place unknown.

- Read to the end of the code (2026-12-11, after the user's push-back): FadeLooseParts made its list once, at the tile's first fade; BetterBlizzFrames detaches the background at its first range update. A tile faded first (a member who joined while the row was hidden) never had its background in the list, and nothing else covers raid tiles (Frames.lua skips FadeDetached for them). Runs 1-5 called its setup before hiding, so detached first: the one order that hides the hole. Offline Tools/offline/looseparttile.lua: 2 FAIL on the old code (detached after the fade; set back to 1 while hidden), ALL PASS with the fix, both clients.
- Fix: Frames.lua FadeLooseParts hooks each listed part's SetAlpha/SetAlphaFromBoolean (another addon's write kept as its own, the fade put back at once); FadeDetached.lua's SetIgnoreParentAlpha hook hands a part detached inside a faded tile to ns.LoosePartDetached (into the list, faded at once).
- Run 6 changes bbfhide to the real order: each background un-detached and the tile's list dropped before hiding; its range update then detaches while hidden. New verdict: each background set down at once.

- q874c (retail, 5-person follower dungeon, with the fix): 3 PASS, 2 FAIL, 0 errors. Right after its update each background was "in loose list true, cinematicAlpha 1" (taken at once, the fix working); 1 s on all set down; back up fine. Shots: frames up before; NOTHING at the party spot right after its update or later (only the Pets row's "Ash", not hidden by the test). Both FAILs are the test's judging: (1) "hidden 3 s" counted a not-detached background ("none yet", it follows its frame) as up; (2) "at once" read "last 1" (0 x2, up x1): our 0 was set inside its SetAlpha(1) before the test's later hook recorded the 1. (2)'s hook order is the reading that fits, not proven: whether our hook was on before the test's (a fade earlier in that login) isn't known.
- Test fixed: a not-detached background isn't counted; "at once" judged by our list (in it, held), the screen by the shot.

## Reevaluation before run 7

- Broke: runs 1-5 tested the wrong order (detached before hiding), from not reading the code to the end first; q874c's two FAILs were verdicts judging hook order and never-set parts.
- Unknown: the fix on Forever (q874c was retail); whether Forever's secret alphas change the list path (LoosePartDetached reads no alpha it can't: Own() takes 1 for a secret).
- Covers: run 7 = the same steps on Forever, verdicts judged by our list and the shots. The one-client rule needs it; nothing else is open.

## Reevaluation before run 4
- Broke: I assumed the test could read the backgrounds' alpha. On Forever it reads secret, and Textures have no GetEffectiveAlpha. Two runs before that were lost to setup (addon not loaded; per-character enable).
- Unknown:
  - After we set a background to 0, does BetterBlizzFrames' range update (from the game's own range checks, or its call) set it back to 1 while hidden?
  - If it does, does anything of ours set it back down (our frame keeper re-running FadeLooseParts when it puts the member frame back), and how soon?
  - Does BetterBlizzFrames' SetAlphaFromBoolean on the member frame itself bring the frame back up while hidden?
  - Why Papyrus saw only Member2 (party1), not Member1 (player)? Its player branch differs (BetterBlizzFrames.lua: solo player path).
- Covers: bbfhide hooks each background's and frame's SetAlpha and SetAlphaFromBoolean. "hidden 3 s" counts the sets from the game's range checks (q1, q3); "its update, at once / 1 s on" counts after its own call (q1, q2); each is logged per member, so Member1 vs Member2 shows (q4, partly: why it differs only if their counts differ). A screenshot shows what's on screen.

# Polestar (Polestar Guides)

Version read: v0.5.0.2 (_forever_ only, latest as of 2026-12-16; GitHub Polestar-Guides/polestar), 2026-12-16 (code read, not yet proven by a run). Not installed in Retail / Classic Era here.

## What it is
A leveling guide suite for WoW Forever: steps to follow, a waypoint arrow, map pins, quest tooltips, small trackers. Core folder `Polestar`; guides in `Polestar_Guides*`, settings in `Polestar_Options` (loads on demand), skins in `Polestar_Skins`. Optional: EllesmereUI (it reads its look and defers its QoL jobs to it), TomTom.
- Guide window `PolestarGuideFrame` (UI/GuideFrame.lua:4206, strata MEDIUM, `ns.UIParent` = `PolestarUIParent`): tabs, navigator, step list. Stands in for the game's quest tracker.
- Waypoint arrow `PolestarNavArrow` (Nav/Arrow.lua:803).
- Docked action buttons: `PolestarStepButton`, `PolestarTargetAnchor`, `PolestarTargetRow<n>` (QoL/Buttons.lua:5498, :4406, :4347), secure; they follow the guide window (`GF.DockFollow`, hideButtonsWithGuide = true).
- Floating launcher `PolestarLauncher` (UI/Launcher.lua:132, `ui.launcher` off by default).
- Small trackers (UI/Trackers.lua): flight timer, instance tracker, dungeon tracker, party panel, XP mark.
- Toasts `PolestarToastLine`, rare cards, GuideEnd / Welcome / WhatsNew windows (windows: left alone).

## How a player starts it
- `/polestar`, `/pole`, `/ps` (Core/Init.lua:1802-1805), `/way` (Nav/Journey.lua:1004). First login shows `PolestarWelcome` (UI/Welcome.lua:3061). A guide is picked in the window (Choose guide button).
- Saved: `PolestarDB` (account), `PolestarCharDB` (per character). Read by `ns.Get("ui.shown")` etc.

## What each frame needs before it shows
- Guide window: `ui.shown` true, and not hidden by `GF.RulesHide()`: a fight with `ui.combat = "hide"`, an instance with `ui.instance = "hide"` (default), a flight with `guideWindow.hideTaxi`, or Pause (UI/GuideFrameWindow.lua:42-59).
- Arrow: `nav.arrow` on and a step with a place; `hideArrowWithGuide` default false (Nav/Nav.lua:55).
- Docked buttons: a step with an item / target; hidden with the guide (`hideButtonsWithGuide`).

## What it does by itself that can surprise a test
- It sets its own alpha: `F:SetAlpha(targetAlpha())` (GuideFrameWindow.lua:79) and `Anim.To(F, "alpha"...)` (:76) from `ui.opacity`, combat fade, and `guideWindow.idleAlpha` when the cursor is away. Arrow: `frame:SetAlpha(a)` (Nav/Arrow.lua:1948). Needs `hookAlpha`.
- Mouse stays on: `F:EnableMouse(true)` (GuideFrame.lua:4219) and OnEnter -> `GF.HoverIn()`; a window faded to 0 still takes the mouse (code read; whether its step tooltips then show is not known).
- It knows other addons park it out of sight: a scale under 0.2 reads "out of sight" (`ns.OutOfSight`, Core/Init.lua:1442) and it prints a notice. Never set its scale that low ourselves.
- `hideQuestTracker` (QoL/Toggles.lua:23) hides the game's ObjectiveTrackerFrame; it hooks `QuestObjectiveTracker.UpdateSingle` (Quests/KeptFor.lua:129, QuestLevels.lua).

## What our support does (2026-12-16, Support/Polestar.lua)
- Proven by run q1960 (2026-12-16, forever, Polestar alone): rows plsGuide, plsArrow, plsTargets hide, stay hidden and come back (PASS); PolestarMinimapButton is covered by the minimap addon buttons row; 0 dev errors, 0 blocked. Item, hearth, target, rare and bag buttons hide and stay hidden but weren't shown (no item, target or rare on that step): "comes back" can't tell. Launcher (off by default) and Travel button weren't made: the recipe now turns the launcher on; the travel button needs a travel step.
- The one NOT COVERED frame was its XP-bar mark ("Guide: 8 (39%)", QoL/XPMark.lua, a child made under the game's XP bar): left alone in Support/Polestar.lua, the XP bar's row decides.
- Rows, one frame each: plsGuide (PolestarGuideFrame, follows the Quest tracker row), plsArrow (PolestarNavArrow), plsTargets (PolestarTargetAnchor + PolestarTargetRow<n>, one list), plsItem (PolestarQuestItemButton), plsHearth (PolestarHearthButton), plsTarget (PolestarTargetButton), plsRare (PolestarRareButton), plsBag (PolestarBagButton), plsTravel (PolestarTravelButton, Nav/Prompts.lua:68), plsLauncher (PolestarLauncher). All hookAlpha: the window (GuideFrameWindow.lua:76,79) and the arrow set their own alpha, the buttons on each hover and fight (QoL/Buttons.lua:1071). The buttons are secure: alpha only.
- Left alone, with why: Tools/offline/addon-frames/Polestar.txt. PolestarStepButton is a key binding only, never shown. PolestarUIParent is the layer holding every window: never faded.
- No ns.HOVER_BY_RECT: the guide window keeps its mouse on while faded (GuideFrame.lua:4219), so the ordinary hover finds it.
- Unnamed trackers (flight timer, dungeon tracker, party panel, XP mark, Trackers.lua): left to the addon kit, which says which draw on screen.
- Clash: its option qol.hideQuestTracker (off by default) calls Hide() on ObjectiveTrackerFrame (QoL/Toggles.lua:206-222); we only change alpha, so nothing undoes the other. Its hooksecurefunc on QuestObjectiveTracker.UpdateSingle (Quests/KeptFor.lua:129) runs after the game's: no taint path of ours.

- Run qe227 (2026-12-16, forever): every frame on screen covered, rows 28 pass / 0 fail / 7 can't tell, 0 errors. The XP bar carries two of its frames, both left alone (the guide mark, QoL/XPMark.lua, and the "+1 level" quest overlay, QoL/QuestXP.lua). Its class toast (PolestarClassToast) is left alone. Open: 3 PlayerFrame alpha diffs in the kit (secret at the baseline, 1 with Polestar), cause not known.

## Ready recipe (Dev/PolestarSupportTest.lua)
- The global `Polestar` is its whole addon table (Core/Init.lua:11): `Polestar.Get/Set("ui.shown")`, `Polestar.GetStored`, `Polestar.CharState()` (= PolestarCharDB), `Polestar.Engine.StartGuide()` (opens the starting guide in a tab, Engine.lua:13024), `Polestar.Engine.TabIds()`, `.TabLiveSteps()`, `.CloseTab(index, quiet)`.
- make: closes PolestarWelcome if open (its own close writes welcomeSeen, the old flag is put back), turns ui.shown on, opens the starting guide when no tab is open. putBack closes the tab it opened and restores the flags.
- Not by code: the arrow needs a current step that goes to a place; a guide whose first step goes nowhere leaves the arrow hidden: the recipe says so and shows the clicks.

## Not known yet
- The player's tracker dock addon (name and source not known; not installed here) and its three reported behaviors with EllesmereUI's quest tracker visibility: Never = the Polestar guide stays visible; mouseover = the guide shows when the mouse is away and the quest log when over it; always = the guide window hides but its objective tooltips still show. All three only with the Polestar guide as the dock's active window. Not reproduced, no cause named.
- Whether Polestar's combat fade (ui.combat "fade") fights ours: needs a fight (the addon test has one).
- Which of its unnamed trackers draw on screen in play.
- Whether Retail has a copy (the toc says Forever).

## Proven by runs (2026-12-16, Forever, Polestar alone)
- qa43b (addon kit): 645 probes, 3 differ as declared, 0 FAIL; rows 28 pass / 0 fail / 7 can't tell; every frame on screen covered (qe227 closed the coverage); 0 errors. Baseline saved (addon-check.py --update: Tools/offline/addon-baseline/Polestar-forever.txt).
- q3322 + qd38d + q1594 + qdebd (own test /cine debug polestar): guide hidden by its row stays hidden against Polestar's own opacity, idle fade and ApplyAlpha repaint; its own opacity counts when shown (0.30 = 0.6 x 0.5); arrow up with the guide hidden, hidden by its row, its own opacity shows through; launcher hides by its row; target list (PolestarTargetAnchor) hides by its row with a delay (alpha 1 to ~1.8 s, 0 by 5 s; why it starts later than the launcher: not known).
- PlayerFrame / PlayerBottomManagedFrameContainer alpha swing (secret baseline, 1 with Polestar): q864b login probe: the baseline's secret alpha comes from our own health ease (UI/PersonalResources.lua:727), Polestar calls no SetAlpha on them. Declared with ns.AddonKitExpect (Support/Polestar.lua). Not known: why the ease runs at the baseline login and not the other (health below full is the fit; health reads secret).
- NOT proven: item, hearth, target, rare, bag, travel buttons (never on screen: they need an item, target, rare or a bag to sell, or a travel step); Polestar's combat fade (a fight); the player's tracker dock addon's three behaviors with EllesmereUI's tracker (addon not installed, name unknown).
- **Its guides are addons of their own**: Polestar_Guides, Polestar_Guides_Alliance / _Horde (and Polestar_Nav*, _QuestDB, _ItemDB). Off for a character, Start guide enables them and reloads the UI (UI/Packs.lua:129-132; the user, 2026-12-28). A test that turns Polestar on lists them in `addons` / `addonsLater` (Dev/ModelFadeTest.lua).

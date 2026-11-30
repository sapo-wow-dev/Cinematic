# SpellActivationOverlay

Version read: v3.1.2 (_forever_ only; not installed on retail here, where "SpellOverlay Enhanced" is a different addon), 2026-11-30. The recipe (StartTest), the row and the Shoulder Cam slide proven by runs q5c2d and q1eb0.

## What it is
Proc alerts for Classic-style clients: the curved glows round the middle of
the screen when a proc is up (like the game's own spell alerts), plus glowing
action buttons for the spell to press.
- Its alerts: SpellActivationOverlayContainerFrame (256x256, CENTER of
  UIParent, SpellActivationOverlay.xml:158), holding
  SpellActivationOverlayAddonFrame (alpha 0.5 to start, :164), which holds the
  glows themselves: unnamed frames made on first use
  (SpellActivationOverlay.lua:466-467, overlay + its duration text).
- Its aura container: SpellActivationOverlayAuraContainer, an "AuraContainer"
  frame on the AddonFrame, SetAllPoints, with a visibility state driver
  (components/auracontainer.lua:370-384). Only where the client has secret
  auras (`useAuraContainer`, auracontainer.lua:4).
- Its button glows: on the game's action buttons (ActionButton..., MultiBar...,
  StanceButton, Dominos), components/glow.lua:299-359. They ride on the buttons.

## How a player starts it
Nothing to do: on at login for a supported class. `/sao` or
`/spellactivationoverlay` (options/InterfaceOptionsPanels.lua:503) opens its
options. Saved table: SpellActivationOverlayDB. On MoP and later clients it
may ask once to turn the game's own spell alerts off (CVar
displaySpellActivationOverlays, options/questions.lua:16-60).

## What each part needs before it shows
- Glows: a proc (class data in classes/*.lua), or its Test button.
- The whole alert frame: `SpellActivationOverlayDB.alert.enabled` (opacity > 0),
  options/variables.lua:10-11.
- Out of a fight the AddonFrame dims: 0.5, then down to 0 over about a minute
  (SpellActivationOverlay.xml:177-182); full in a fight.

## Set up for a test
- by code: `SpellActivationOverlayOptionsPanelSpellAlertTestButton:StartTest()`
  shows three test glows (left, right, top), strata DIALOG, kept full alpha
  (options/InterfaceOptionsPanels.lua:240-254); `:StopTest()` takes them off
  (:255-264). The panel's Init runs at load (options/db.lua:225), so both
  exist after login. Works out of a fight (proven q5c2d, q1eb0).
- the test glows are five unnamed frames on SpellActivationOverlayAddonFrame,
  strata DIALOG (q5666's NOT COVERED list: faded with the container's row
  once it's on, q1eb0 7/7).
- by code: alerts off -> `SpellActivationOverlayDB.alert.enabled`/`.opacity`,
  then `SAO` is private: no global to apply it; leave alerts as the player has
  them and report "alerts off in its options" instead.
- out of reach: its SAO table (private), real procs (need the class's talents).

## Surprises
- It sets the container's alpha to its opacity option, and shows or hides it
  with its enable switch, only when options are applied (variables.lua:10-11).
- The AddonFrame's alpha is animated by its own combat fade (xml:166-183) and
  forced to 1 while testing (SpellActivationOverlay.lua:625-636).
- The aura container is a secure-style frame with a state driver, inside the
  AddonFrame. With the test glows up it did not lock the container in a
  fight: IsProtected false, slid -106 against Shoulder Cam's -107 (q5c2d,
  out of a fight -145 vs -145). With real procs on a class that uses the
  aura container, not yet measured.

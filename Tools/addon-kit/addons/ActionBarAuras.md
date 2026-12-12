# ActionBarAuras

Version read: 12.1.7-4 (the same copy on _retail_ and _forever_), the
latest on 2026-12-12 (GitHub xod-wow/ActionBarAuras). Lines marked run 1 are
proven in game (qbc5f, Forever, 2026-12-12); the rest is from its code and the
game's. The game's aura code was
read in the Forever export (there is no retail one).

## What it is
Shows your auras on the action button of the spell they come from.
- A green glow on the button while your buff is up on you, a red one while
  your debuff is up on a hostile target (Options.lua:43-50).
- On it, the time left (bottom left) and the stack count (top left)
  (Options.lua:25-42).
- Two settings pages under Options > AddOns: ABACorePanel, ABAAbilitiesPanel.

## How it's built
- Two unnamed "AuraContainer" frames with no parent, one per unit (player,
  target), made as its files load (ButtonManager.lua:215-221). Kept only in a
  local table: no global leads to them.
- Each action button has one slot in each container. The slot's key is the
  button's name (ButtonManager.lua:172, AddAuraSlot(parent:GetName(), ...)).
- Each square is an AuraButton, a child of its container, only anchored to
  the action button (Overlay.lua:45-53). It takes neither the bar's alpha nor
  its visibility.
- Slots are made at PLAYER_LOGIN (Core.lua:56-57), later for buttons made later.
- Buttons it takes (BarIntegrations.lua:123-151): Dominos' own; else EABButton1
  to 180 (EllesmereUI); else every LibActionButton-1.0* user (ElvUI,
  Bartender4) and the game's buttons too, except the Override bar's.

## The game's rules on those frames (from its code)
- An AuraButton can't be given another parent: ForbiddenAspect ChangeParent
  (Blizzard_AuraButton.xml:22).
- Each square gets DenyTaintedAccessWhenAurasAreSecret once made
  (Blizzard_AuraContainerShared.lua:108). The container isn't given it there.
- Public calls on the container: GetAuraSlotFrame(key), IsAuraSlotEnabled(key),
  SetAuraSlotEnabled(key, on), SetAuraSlotFilterString, SetAuraSlotCandidateFilters
  (Blizzard_CustomAuraContainer.lua:441-478).
- SetAuraSlotEnabled does nothing much when the value is the same, but a change
  rebuilds the list of every slot that's on, one small table each
  (Blizzard_ManagedAuraContainer.lua:218-222, 409-433).

## How a player starts it
Nothing to do: on at login, both kinds on. A slash command opens its settings
(UI/Core.lua:153). Saved table: ActionBarAurasDB (AceDB profiles).

## What each part needs before it shows
- Green square: a button whose spell has its buff up on you, cast by you.
- Red square: the same for a debuff of yours on a hostile target.
- Both: the button's IsVisible() true, the spell and the kind on in its
  options (ButtonManager.lua:150-159).

## Set up for a test
- by code, for any one button, once its containers are found: on the player's
  container SetAuraSlotFilterString(key, "HELPFUL"),
  SetAuraSlotCandidateFilters(key, { isHelpful = true }), then
  SetAuraSlotEnabled(key, true). Any buff you have should then light that
  button, no spell cast. Touches none of its saved settings. (run 1)
- to put it back: a target change or a /reload makes it set its own filters
  again (Controller.lua:58-67).
- by hand: have any buff on you.
- out of reach: its private table (addon.Controller, its profile object).
  Don't call a button's UpdateAction from a test: it taints the button.

## Proven in game (run 1, Forever)
- Its squares stay up with their bars faded to 0: the player's report.
- Both containers found by their methods at our ADDON_LOADED, before any slot is
  made: 215 slots each. GetObjectType says "Frame". The walk took 19.6 ms.
- A container's SetAlpha and one slot's SetAuraSlotEnabled work from our code
  out of a fight, in one and after one. The squares themselves are forbidden
  in a fight: never fade them one by one.
- Its updates go through a SetAuraSlotEnabled replaced on the container.
- 12 slots switched: about 1.4 ms and 116 KB.
- With Support/ActionBarAuras.lua (run 2, q825d, Forever): its squares go and
  come back with their bars, two or all hidden, in CineMode and in a fight.

## Surprises
- A slot it turned off when its button was hidden comes back only with the
  button's next update or a target change: it hooks OnHide, not OnShow.
- Every target change goes over every button (Controller.lua:26-29).
- Its own bug, 12.1.7-4: Controller.lua:40 calls buttonManager:ResizeToButton(),
  but the method is SizeToButton. A button resized in a fight gives an error
  once the fight ends. Not ours if it's in a test's errors.

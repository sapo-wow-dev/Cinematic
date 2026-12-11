# Chattynator

Version read: 247 (_forever_ only; latest on CurseForge, 2026-12-11), 2026-12-11

## What it is
A chat replacement by plusmouse: it hides the game's chat windows and draws its
own. What a player sees:
- Chat windows of its own (window 1 bottom left, 500x280), unnamed frames, with
  a tab bar on top and a button bar on the left (Display/Main.lua:7-191).
- Tabs: General, Guild, Loot, and Combat log (added by its migration while
  "show_combat_log" is on) (Core/Config.lua:26-87, Core/Initialize.lua:46-56).
- A button bar per window: the game's QuickJoinToastButton / FriendsMicroButton,
  ChatFrameChannelButton, ChatFrameToggleVoiceDeafenButton and ChatFrameMenuButton
  are moved into window 1's bar, plus its own buttons (search, copy, scroll to
  bottom...) (Display/Buttons.lua:26-118).
- The game's ChatFrame1EditBox, kept (so the Enter key works), anchored under
  window 1 and resized (Display/Main.lua:233-310).
- Combat log tab: the game's ChatFrame2 reparented into a holder inside the
  window while that tab is picked (API/CustomTab.lua:7-40, Display/Tabs.lua:334-341).
- Windows: ChattynatorCustomiseDialog<skin> (options), ChattynatorCustomiseTabDialog<skin>
  (tab filters), ChattynatorCopyChatDialog (/copy), ChattynatorDialog<n> (its popups),
  BaganatorCustomiseDialogImportDialog (import box).

## How a player starts it
Nothing to set up: it takes over the chat at ADDON_LOADED (Core/Initialize.lua:250-257).
No installer or welcome. Options: /chatty (also /chattynator, /ctnr), the addon
compartment, or `/chatty c <option> <value>` (Core/SlashCmd.lua). `/chatty reset`
wipes its settings and reloads. At login +1 s it offers to turn off a chat addon
it clashes with (Prat, Glass "ls_Glass", Chatter...) (Core/Initialize.lua:60-84).

## What each part needs before it shows
- Windows, tabs, button bar: nothing, shown at load (Core/Initialize.lua:171-177).
- Edit box: shown while typing; "keep_edit_box_visible" (off) keeps it up
  (Core/Overrides.lua:171-215).
- A tab flash: a new message for a tab that isn't picked ("tab_flash_on" = "all"
  by default; "whispers" or never) (Display/Tabs.lua:196-243, Core/Config.lua:113).
- Combat log holder: made the first time the Combat log tab is picked (Display/Tabs.lua:337).

## Set up for a test
- by code: its windows are the children of `ChattynatorHyperlinkHandler` (named,
  the pool's parent, Core/Initialize.lua:165) with `.ScrollingMessages`,
  `.TabsBar` (`.TabsBar.Tabs[i]`, `:SetFlashing(true/false)`), `.ButtonsBar`.
  A flash without anyone talking: `window.TabsBar.Tabs[2]:SetFlashing(true)`,
  false to stop (Display/Tabs.lua:185).
- by code: a line into a tab: `Chattynator.API.AddMessageToWindowAndTab(window, tab, text)`
  (API/Main.lua:142).
- by code: its settings live in `CHATTYNATOR_CONFIG.Profiles[CHATTYNATOR_CURRENT_PROFILE]`;
  the live setter is private (addonTable.Config.Set), so a change needs a reload,
  or `SlashCmdList.Chattynator("c <option> <value>")` takes it at once (Core/SlashCmd.lua).
- out of reach: addonTable (Messages, allChatFrames, Config) is private; reach
  the windows through ChattynatorHyperlinkHandler's children.

Proven in run q76d7 (2026-12-11, Forever, Dev/ChattynatorSupportTest.lua, 18 pass):
its windows found by ChattynatorHyperlinkHandler's children; window alpha held
at 0 against its timer; tab 2 SetFlashing(true) ignores its parent's alpha and
stays hidden when faded by us; our message filter is run with its message frame
(an unnamed frame carrying GetMessageRaw); ScrollingMessages:AtBottom works;
ChatFrame_OpenChat brings up ChatFrame1EditBox under window 1. A whisper to
UnitName("player") isn't sent on Forever ("No player named 'Sapo'").

## Surprises
- Every window SetIgnoreParentAlpha(true) (Display/Main.lua:13): fading a parent
  never fades it. ChattynatorHyperlinkHandler itself sits at alpha 0 (Main.lua:26).
- Its own fade: a 0.08 s ticker per window sets the window's alpha, back toward
  1 when hovered / typing / a fresh line is up, else down to "faded_alpha" (0.5)
  (Main.lua:161-190). It copies window 1's alpha onto ChatFrame1EditBox every tick.
- A flashing tab SetIgnoreParentAlpha(true) in the Dark (default) and Boxed skins
  (Skins/Dark.lua:317, Skins/Boxed.lua:246): it shows through any fade of its window.
- The game's chat windows and tabs are parented to a hidden frame and lose their
  events at PLAYER_ENTERING_WORLD + 0 (Core/Overrides.lua:117-158); ChatFrame1
  keeps only whispers and CAUTIONARY_CHAT_MESSAGE. ChatFrame1Tab.IsVisible is
  replaced with one that says true.
- It hooks DEFAULT_CHAT_FRAME.AddMessage to copy prints into its own log
  (Core/Messages.lua:212-253).
- It sets the CVar whisperMode to "inline" at VARIABLES_LOADED (Core/Overrides.lua:160).
- FloatingChatFrameManager's events are all unregistered (Core/Overrides.lua:94).

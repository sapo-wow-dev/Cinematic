# EnhanceQoL chat window (module EnhanceQoLChatSocial)

Version read: 13.30.1 (_forever_, interface 16001), 2026-12-16. Read from the
installed files only (its GitHub repository isn't public: the latest version
can't be checked by latest_version.py; CurseForge project 1076354 / Wago
aN0Ykv6j). 13.30.1 is newer than the 13.30.0 betas the player report named.

## What it is
EnhanceQoL is a large quality-of-life suite; its chat module
(EnhanceQoLChatSocial, load on demand, loaded by EnhanceQoL at login:
EnhanceQoL_Camelot.lua:7408) holds chat windows, chat history, instant
messages, ignore tools and mail logs. Only the **chat window** matters here:
- an optional window that draws the main chat itself, off by default
  (`db.chatPrototypeEnabled`, Settings_ChatFrame.lua:92; default false,
  Init.lua:467), with a header with tabs, a toolbar (search, history, copy,
  channels, the game's chat menu button, quick join, voice mute and deafen),
  an input prompt line, its own appearance and fade settings
- tabs that can be detached into windows of their own
  (ChatFrameFeatures.lua:624)
- its own chat log (`saveMessages`, default true, ChatFramePrototype.lua:79,
  ChatFrameFeatures.lua:300) and copy box

## How a player starts it
Options > AddOns > Enhance QoL > Chat > Chat Window: tick the chat window
setting (Settings_ChatFrame.lua:92). It starts at once (`ApplyEnabled` ->
`Attach`, ChatFramePrototype.lua:3075). Turning it off asks for a reload: the
frame stays up till then (3077-3081). Its own settings window: the "Open"
button there (`chat:OpenChatSettings`).

## What each part needs before it shows
- EQOLChatLinkReceiver: made at load from ChatFrameLinkReceiver.xml: hidden,
  alpha 0, a ScrollingMessageFrame that only receives hyperlink clicks. It is
  NOT the window. (proven by reading: the window is made as its child,
  ChatFramePrototype.lua:1755, and `receiver:SetAllPoints(window)`.)
- EQOLChatFramePrototype (the window, a named Frame, parent the receiver):
  made by `Attach` once `chatPrototypeEnabled` is true and the game is
  logged in and out of combat (3084-3103). `SetIgnoreParentAlpha(true)` on it
  (1667): the receiver's alpha 0 doesn't reach it.
- the prompt line (`chat.input`, a Button in the window, 1835): shown while
  `inputAlwaysVisible` (default true) and `SetIgnoreParentAlpha(always)`
  (2368): it ignores the window's alpha, so a fade of the window alone
  leaves it up.
- detached tab windows: unnamed Frames, parent the receiver
  (ChatFrameFeatures.lua:632, CreateDetachedView), kept in
  `chat.detachedWindows[tab]`, released ones in `chat.detachedPool`.
- the game's input box: ChatFrame1EditBox is re-parented to the window
  (3067), so it fades with the window.
- the game's chat menu button (ChatFrameMenuButton) goes into the toolbar's
  quick-chat slot (AttachQuickChat, 1447-1470); QuickJoinToastButton in the
  quick-join slot (1597). This is why Cinematic's Load refused the
  receiver: it holds that row's frame.
- the game's windows and tabs are parked in a hidden frame
  (ParkNativeChat, 1560-1575); their events turned off, ChatFrame1 keeps
  whispers (ClaimChatEvents, 1540). The filters run with
  `self.chat` = DEFAULT_CHAT_FRAME = ChatFrame1 (OnChatEvent, 2797-2801).

## Set up for a test
- by code: `EnhanceQoL.db.chatPrototypeEnabled = true` then
  `EnhanceQoL.ChatFramePrototype:ApplyEnabled()` -> the window made and shown
  (the ready recipe, Dev/EnhanceQoLChatSupportTest.lua). Whether the call
  works in the same session is what the first run proves.
- off: `db.chatPrototypeEnabled = false` and a reload (its own rule).
- by hand (the recipe's guide): tick the Chat Window setting, /reload.
- out of reach: its settings window and tab editor are its own; nothing else
  needed.

## Surprises
- `chat.frame`, `chat.input`, `chat.body` are fields of the chat object
  (`EnhanceQoL.ChatFramePrototype`), read raw. Not known: the other field
  names (the probe step logs them all).
- Its idle fade (`fade`, `fadeHeader`, `fadeToolbar`, off by default) plays an
  Alpha animation on the window with `SetToFinalAlpha(true)` and sets
  `SetAlpha(1)` when it wakes (ChatFramePrototype.lua:670-676, 1920). So it
  sets its own alpha: the window is followed (hookAlpha), as Chattynator's.
- ChatControlVisibility.lua hooks SetAlpha / EnableMouse of
  ChatFrameChannelButton, ChatFrameMenuButton and ChatFrame1Tab when its own
  "Chat control visibility" setting is not default (default is default).
  Not known whether that fights our fade of those buttons' rows.
- Not known: whether its own chat log and copy are the only feature clash
  (the Support file yields Keep chat history and Copy chat button while the
  window is on); the history window's (ChannelHistory) frames; the mailbox
  and trade log frames of the module are windows, left alone.

## Proved by runs (2026-12-16)
- q8089 / q7e58 (eqolchat, forever, 13.30.1): window turned on in-session by `ApplyEnabled()`, found and faded by us with its prompt line (own alpha followed, after q8089's 2 fails); detached tab window hides and returns; a line, scrolling up and typing bring it up; after off + reload the game's chat is back.
- q0895 / q991b (addonkit, forever): the chat rows its window replaces are declared in Support/EnhanceQoLChat.lua (`ns.AddonKitExpect`, literal addon names: diff.py reads the text); `diff.py check` = 20 as declared, 0 FAIL. PlayerFrame alpha "secret" in q0895 was baseline noise (gone in q991b).
- Not proved: Chat control visibility hooks vs our fade of its buttons, Why window names for its unnamed frames, its idle fade.

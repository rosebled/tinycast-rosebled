- **Raycast extensions.** Raycast extensions run again from your existing installs, behind their own
  switch in Settings → Extensions (seeded from the old switch, so nothing to redo). Import from Raycast,
  the Raycast Store, `raycast://` links, menu-bar commands and the *Theme* command all work; a backup
  or settings.json import never switches them on.
- **Widgets.** A row of Raycast-style cards in the launcher until you type: Calendar, Note, Currency,
  Weather, Now Playing, World Clocks, Flight Tracker, AI Usage, AI Chat Sessions, CPU, Memory and
  Network, plus widgets from Raycast extensions. Drag them into place in *Manage Widgets*, and
  right-click a card to resize or remove it. From an empty search, press ↑ to select a card, ← and → to
  move, ↩ to open it and ⌘K for its actions. Settings → Widgets (under Launcher) turns the row on and
  off and sets up the cards.
- **Apple SpeechAnalyzer dictation.** A third recognizer (Settings → Dictation → Recognizer) that uses
  the speech recognition built into macOS: no model to download, and it follows your system language.
  With *Insert while recording* on, text is pasted as each phrase settles.
- **Live transcript.** With Apple SpeechAnalyzer, your words appear above the microphone as you speak.
  Turn it off with *Show live transcript*.
- **Run in Terminal.** A fallback that runs what you typed in Terminal, Ghostty or iTerm, picked in
  Settings → Fallbacks → *Terminal app*.
- **Search bar icon.** Swap the magnifier for any emoji (Settings → General → Appearance).
- **Search text size.** *Large* (the default) or *Small* search text (Settings → General → Appearance).
- **Raycast themes in the compact bar.** A theme's gradient colors the compact bar too, and the window
  expands on your first keystroke without a grey flash.
- **Quick AI hint in the compact bar.** The *Quick AI ⇥* hint shows in the compact bar as well as the
  expanded window.
- **Brighter search prompt.** The *Search for apps and commands…* placeholder is easier to read.
- **Full app menu.** The bottom-left menu shows *Quit Tinycast* without scrolling.
- **No dead iCloud Sync pane.** iCloud Sync needs an Apple-signed build, so this fork's builds hide
  it instead of showing a switch that can't work.
- **Beta channel.** Settings → About → *Update Channel* → *Beta* installs this fork's builds of each
  upstream beta. *Stable*, the default, installs releases only.
- **Updates from this fork.** About shows *🌹 Rosebled Edition*, and Check for Updates installs this
  fork's releases.

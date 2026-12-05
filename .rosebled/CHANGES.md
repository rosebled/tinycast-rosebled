- **Apple SpeechAnalyzer dictation.** Settings → Dictation → Recognizer → *Apple SpeechAnalyzer* uses
  the speech recognition built into macOS, so there is no model to download (*Install* fetches Apple's
  language assets once). It follows your system language. With *Insert while recording* on, text is
  pasted as each phrase settles.
- **Live transcript.** With Apple SpeechAnalyzer, your words appear above the microphone as you speak,
  in-progress words dimmed until they settle. Turn it off with *Show live transcript*.
- **Run in Terminal.** A launcher fallback runs what you typed in a new terminal window. Pick
  Terminal, Ghostty or iTerm in Settings → Fallbacks → *Terminal app*, and the row takes its name
  and icon (*Run in Ghostty*).
- **Search bar icon.** Settings → General → Appearance → *Search bar icon* swaps the magnifier at the
  left of the search bar for any emoji you like.
- **Search text size.** Settings → General → Appearance → *Search text size* picks *Large* (the default)
  or *Small*, a smaller query and prompt in the search bar.
- **Quick AI hint in the compact bar.** The *Quick AI ⇥* hint now shows in the compact bar too, fading in
  as the compact shortcuts slide out.
- **Full app menu.** The menu behind the bottom-left button is tall enough to show *Quit Tinycast*
  without scrolling.
- **No flash when typing.** Under a Raycast theme, the window no longer flashes grey as it expands
  on your first keystroke; the theme's colors are there from the start.
- **Themed compact bar.** A Raycast theme's gradient now colors the compact bar too, matching the
  expanded window.
- **Crisper launcher prompt.** The *Search for apps and commands…* placeholder is brighter and easier
  to read.
- **Rosebled Edition.** About says *🌹 Rosebled Edition* and links here, and the in-app updater installs this
  fork's releases.
- **Beta channel.** Settings → About → *Update Channel* → *Beta* updates Tinycast to this fork's builds
  of each upstream Tinycast beta, published here as pre-releases, and to any newer release once it ships.
  *Stable*, the default, takes releases only.
- **In-app updates.** Rosebled’s release bundle is recognized as the stable channel, so
  Check for Updates can check this fork’s releases.
- **Settings kept through the rename.** The fork was renamed from Roseblud to Rosebled, which renamed
  its settings keys too; on the first launch after updating, your picks — search bar icon and text
  size, terminal fallback, dictation recognizer and update channel — are moved across, not reset.

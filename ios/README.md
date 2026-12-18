# MimiLab for iPhone

Open **MimiLab.xcodeproj** in Xcode and choose the MimiLab scheme. The deployment target is iOS 17. The app uses SwiftUI, SwiftData, AVFoundation and the official YouTube iframe player in WKWebView. No third-party packages are required.

## Install a development build

1. In Xcode settings, add your Apple account. Select the MimiLab target, then **Signing & Capabilities** and your development team. If needed, give the app a unique bundle identifier.
2. Connect your iPhone, trust the Mac, and enable Developer Mode when prompted.
3. Select the phone as the run destination and press **⌘R**.

## Practice

Tap the JLPT starter lesson or import a YouTube link. Save a video for later or open it immediately. Playback requires internet access. Tap a sentence to play from its timestamp. Dragging the transcript disables Follow, and tapping Follow turns it back on. Repeat locks playback to the chosen line. Save lines with the bookmark button and revisit them from the ellipsis menu.

Use the sliders menu for furigana, romaji and translation visibility. Explain shows Japanese parts of speech and dictionary forms. Tap Shadow to pause the video and record yourself. Stop and tap Hear my voice to compare. The recording is temporary and stays on the phone.

## Sharing from YouTube

You can paste links directly. For a Share menu shortcut, create an Apple Shortcut that accepts URLs in the Share Sheet. URL-encode the shared URL, put the result after `mimilab://import?url=` in a URL action, and use Open URLs. This opens a confirmation form. The project does not install a separate Share Extension.

## Data and limits

The app uses https://mimilab.vercel.app/lesson and /translate. It sends video IDs, language preferences and any imported UTF-8 SRT/VTT lines to MimiLab. Enabled translations send text through the backend to Google Translate. The backend handles YouTube and optional Supadata access. Keep all provider secrets on the server.

If captions are unavailable, use Import SRT or VTT. YouTube limits, restricted embeds and unavailable translations can still affect playback and lessons. The library, playback positions, bookmarks and fetched transcript data are on-device. Browser history does not sync. Changing language selections through re-import replaces the cached transcript. Remove an entry by swiping left.

## Checks

Run from the ios directory on macOS with Xcode installed.

```sh
swiftc MimiLab/Lesson.swift Tests/main.swift -o /tmp/mimilab-tests
/tmp/mimilab-tests
xcodebuild -project MimiLab.xcodeproj -scheme MimiLab -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

Pass a saved Japanese /lesson JSON response to the test executable to check the API payload. A successful unsigned build still requires signing for device installation.

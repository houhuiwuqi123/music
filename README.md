# AURU MUSIC — SwiftUI iOS Player

A modern, local-first music player built with SwiftUI and AVFoundation for iOS 16 and later.

## Features

- Imports multiple audio and video files with SwiftUI's native `fileImporter`.
- Copies imported audio into the app's Documents/Imported Music directory.
- Recursively detects compatible files copied directly into the app's Documents directory.
- Reads title, artist, album, duration, and embedded artwork with `AVURLAsset`.
- Plays through `AVPlayer` with play/pause, seeking, previous/next, shuffle, list repeat, and repeat-one modes.
- Provides Home, Songs, Artists, and Playlists tabs with global search.
- Tracks recent plays when playback starts; increments song/video play counts only when AVPlayer reaches the end. Skipping, pausing, or switching media does not increment counts. Each completed repeat counts once.
- Supports persistent playlists; a song can belong to multiple playlists.
- Candy Plaza shows online listeners, their cities and opt-in now-playing information on a searchable globe.
- The mini-player and song-row playlist selector stays open for multiple selections. Tap an already selected playlist to remove the song; tap Done or dismiss the sheet to close it. Song details use the same membership toggle.
- Supports custom covers for songs and playlists through the native Files importer.
- Provides song details with metadata, playlist assignment, and permanent local deletion.
- Provides playlist details with cover upload and add/remove song management.
- Song rows provide an ellipsis menu for details, playlist assignment, play-next, rename, and permanent deletion.
- Deduplicates imported and discovered songs by normalized title, artist, album, and duration.
- Song deletion asks whether to hide the song from the library while keeping its sandbox file or permanently delete the app's local copy.
- Music and playlist rows support native full-swipe deletion with confirmation choices.
- Playlist rows support right-swipe deletion as well as the existing left swipe. Every playlist deletion entry offers only two actions (plus Cancel): delete the playlist while keeping music, or delete the playlist and its local audio files. Local-file deletion also clears the songs from the library, other playlists, and playback statistics. If a file cannot be deleted, the error is shown and the playlist is kept; any files already deleted remain deleted.
- Empty artist and playlist data no longer render empty glass cards.
- The app icon asset is configured at `AURU MUSIC/Assets.xcassets/AppIcon.appiconset/AppIcon.png`.
- Reads embedded lyrics and supports uploaded UTF-8 LRC/text lyrics with synchronized scrolling in Now Playing.
- Imports UTF-8 `.lrc` files as lyrics, never as audio/video. Batch selection associates lyrics with the same filename stem, regardless of selection order, including deduplicated songs and renamed local copies. Standalone LRC imports require an unambiguous matching song; missing/ambiguous matches are reported rather than assigned to an arbitrary song.
- Cleans deleted songs out of playlists and playback statistics automatically.
- Shows local videos in global search and on the matching artist page, then plays them with the system video player.
- Includes a floating mini player and full Now Playing screen in a dark glass design.
- Includes Chinese/English/Arabic settings (Arabic switches the whole app to right-to-left; the first launch follows the device language), notification permission, version, policy, and support views. All strings live in `Services/Localization.swift`; permission prompts are localized in `en.lproj`, `zh-Hans.lproj` and `ar.lproj/InfoPlist.strings`.
- Candy广场 requires accepting the community rules before it connects or publishes anything. Every user row has a “…” menu to report (sent signed to the node, see `backend/README.md` → 广场审核) or block (stored on the device; Settings → Blocked People to undo). Nicknames are filtered for banned words.
- Recognize Music uses Apple ShazamKit without saving microphone recordings.
- Sends an optional local notification after media import completes.
- Uses the playback audio session and background audio mode.

## Run

1. Copy this folder to macOS with Xcode 15 or newer.
2. Open `MusicPlayer.xcodeproj`.
3. Select the **AURU MUSIC** target.
4. Under **Signing & Capabilities**, choose your Apple Developer Team and change the bundle identifier if needed.
5. In the Apple Developer portal, open Identifiers → the app's App ID → App Services and enable **ShazamKit** (needed for music recognition).
6. Choose an iPhone simulator or connected iPhone and press **Run**.
7. Tap the import button and choose audio files from the Files picker.

The deployment target is iOS 16.0. The iOS target does not depend on WebRTC.


## How local files are recognized

The app cannot read arbitrary files elsewhere on an iPhone because iOS apps run in a sandbox. Use either supported workflow:

1. **Native Files picker:** tap the import button in the app. SwiftUI `fileImporter` opens the system Files interface. Selected files from On My iPhone, iCloud Drive, Downloads, or an installed provider are accessed through security-scoped URLs, coordinated with the provider, copied into `Documents/Imported Music`, and indexed immediately.
2. **Finder or iTunes file sharing:** connect the iPhone to a Mac or PC, open its Files/File Sharing section, select **AURU MUSIC**, and copy audio files into the app. Reopen or foreground the app to scan Documents automatically.

The project enables both `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace`. The scanner accepts every file type declared by iOS as audio or movie. It also explicitly recognizes common audio extensions including MP3, AAC, M4A/M4B, WAV, AIFF, CAF, FLAC, AC3/EAC3, AMR, OGG/OGA, Opus and WMA, plus common video containers including MP4, MOV, M4V, MPEG, 3GP, AVI, MKV, WebM, MTS/M2TS and TS. FLAC is supported directly through AVFoundation on current iOS versions. Playback of any container still requires its internal codec to be supported by the installed iOS version.

For lyrics, select `Song.mp3` and `Song.lrc` together, or import `Song.lrc` after importing the matching song. Imported lyrics are stored next to the local audio copy and persisted in its library entry. During Documents scans, same-stem LRC files fill missing lyrics on both new and already indexed songs; a match in the same directory takes precedence. Embedded lyrics and manually edited/uploaded lyrics are preserved during scans. Unmatched sidecars are left untouched, so they can be picked up after their song is added. Import/scan error alerts show at most five file details plus the remaining failure count.

### Development and Simulator files

- In Simulator, first place media in a location visible to the simulated **Files** app, such as iCloud Drive or a provider exposed in Browse, then use the app's import button.
- On a development iPhone, choose files from **On My iPhone**, **Downloads**, iCloud Drive, or another enabled Files provider.
- Provider and iCloud files may be placeholders. The app uses `NSFileCoordinator` while its security-scoped permission is active, allowing the provider to download the selected file before it is copied.
- Direct access to arbitrary Mac folders or paths outside the iOS sandbox is intentionally unavailable. Files must be selected through `fileImporter` or copied through Finder file sharing.

## Structure

- `AURU MUSIC/Models/Track.swift` — persisted audio model and duration formatting.
- `Models/Playlist.swift` — playlist, artist grouping, and play-stat models.
- `Services/LocalMusicLibrary.swift` — document import, sandbox copying, metadata, persistence, and deletion.
- `Services/MusicDataStore.swift` — persistent playlists, recent history, and rankings.
- `Services/AppSettings.swift` — app language, notification preference, and localized labels.
- `Player/MusicPlayerViewModel.swift` — AVPlayer engine and playback state.
- `Views/RootView.swift` — global toolbar, search, tabs, native SwiftUI `fileImporter`, and floating player.
- `Views/FeatureViews.swift` — Home, Songs, Artists, Playlists, and detail screens.
- `Views/GlassComponents.swift` — reusable dark glass cards, rows, and backgrounds.
- `Views/MiniPlayerView.swift` — persistent bottom controls.
- `Views/NowPlayingView.swift` — artwork, seek slider, controls, and repeat mode.

## Notes

The repository is generated on Windows, where Xcode and the iOS SDK are unavailable. Build and signing must be performed on macOS. Add an AppIcon asset in Xcode before App Store distribution.

### Candy广场 (DHT network)

Candy广场 is a decentralized network of iOS apps and browsers. Architecture, protocols and deployment: [backend/README.md](backend/README.md).

- **Joining.** The app fetches `https://music.webtrc.eu.cc/api/bootstrap` (the initial node list, cached for later launches) and connects to a lightweight node's `/ws` gateway. It authenticates with its own Ed25519 libp2p identity, which is kept in the Keychain; the peer ID is the same one js-libp2p/go-libp2p would compute.
- **Publishing.** When enabled, signed updates contain profile, city and listening metadata with an empty files array. The iOS target excludes the legacy transfer and preview sources. Web transfers remain separate.
- **Globe.** The plaza shows a slowly turning globe (SceneKit, Natural Earth 1:110m land, draggable). Every user lights a dot at their coarse location: the node's GeoIP city coordinates rounded to 0.1°, carried in the signed `geo` field. Online dots are dark and pulse, offline ones turn gray, then disappear 60 seconds later. Tapping a dot rotates to it and filters the user list to that place; tapping a user's region does the reverse. Users without a location (old clients, unknown IPs) are listed but have no dot.

Checks: `node scripts/verify-candy-connection.cjs` (source consistency across Go/JS/Swift; `--live` checks the public gateway handshake). On macOS also run `node scripts/verify-candy-disk.cjs` (compiles the production codecs and disk actor, cross-verifies a Swift-signed announcement with the JS implementation) and `node scripts/verify-candy-ios.cjs` (unsigned simulator build). Backend and web tests: `go test ./...` in `backend/`, `npm test` in `web/`.

### Regression checks on iOS

- Two phones plus one browser: each sees the others' stars or list entries. Edit nickname/avatar and confirm it updates elsewhere. Toggle publicity in Settings: the star disappears immediately and the setting survives relaunch.
- Confirm listening updates on a second device, including pause and track changes. Check that files is empty, even if a browser advertises a file. No preview or download action should appear.
- Switch between Wi-Fi and cellular and verify presence reconnects.
- Kill the sender: its star turns gray within seconds on its own node (90 seconds elsewhere at most) and is removed 60 seconds later.
- Check that blocking, reporting, profile editing and opt-out still work across nodes.
- Verify the astronaut background with no online peers, the lunar background with peers (including paused ones), and no background change when search hides every result.

- Right-swipe or left-swipe a playlist row and use the playlist detail deletion menu. Each entry should show the same two choices plus Cancel. Cancel must leave everything unchanged. Keeping music must only delete the playlist. Deleting local music must remove the audio files, library songs, memberships in other playlists, and play stats; check after relaunch/foreground scanning. Test an empty playlist and a file-deletion failure (the playlist should remain, with an error).
- Import an audio file and its same-stem UTF-8 LRC together (select lyrics first as well as audio first). The lyrics should display without an audio-read error. Repeat with an already imported/deduplicated song, and with an existing local filename collision.
- Copy audio/LRC pairs into Documents using file sharing. Foreground the app, then add an LRC for an already indexed song and scan again. Check lyrics attach without replacing embedded or manually uploaded lyrics. Try uppercase `.LRC`, unmatched lyrics, invalid UTF-8, and ambiguous same-stem audio files; failed imports should explain the issue.
- Start, pause/resume, skip, and switch songs/videos before the end: counts should not change, while recently played songs should update at start. Let playback finish in list/repeat-one modes: each completion should add exactly one play, including in the background.
- Open the mini-player playlist selector, add the song to multiple playlists, then tap a checked playlist again. The check should disappear immediately, the sheet should stay open until Done/dismissal, and changes should survive relaunch. Verify the same toggle behavior from song rows and song details.

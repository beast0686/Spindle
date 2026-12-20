> Research findings for [#5](https://github.com/beast0686/Spindle/issues/5). Throwaway branch, never merged. Written by a Gemini Hydrogen (medium) agent on 2026-12-21; verify before relying on it.

# On-Device Files on iOS vs Android and Flutter Full-Tier Implementation

## Answer

* **Android — Full Tier achievable (High confidence):** On-Device Files means audio in Android's shared storage indexed by **`MediaStore`**, plus optional user-picked folders/files. Spindle can browse songs, albums, artists, and genres at Full Tier via `MediaStore` (`READ_MEDIA_AUDIO` on API 33+, `READ_EXTERNAL_STORAGE` on API ≤ 32) and play `content://` URIs directly with **`just_audio`** (`0.10.6`) + **`audio_service`** (`0.18.19`). Because `MediaStore.Audio.Playlists` was deprecated in Android 12 (API 31), Spindle should manage playlists in its own local database or as `.m3u` files.
* **iOS — Full Tier achievable for sandboxed/imported files (High confidence); Caveated for `MPMediaLibrary` synced songs (Medium confidence):** iOS has no shared `MediaStore` for arbitrary files. Instead, On-Device Files must be split into:
  1. **App-managed files (Recommended primary route):** Files placed in Spindle's `Documents/` folder via **Files app / Finder File Sharing** (`UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace`) or imported via **`file_picker`** (`UIDocumentPickerViewController`, copying into the sandbox). Spindle indexes tags and embedded artwork in pure Dart with **`audio_metadata_reader`** and plays local `file://` paths with **`just_audio`** + **`audio_service`**.
  2. **Computer-synced songs in `MPMediaLibrary` (Optional secondary route):** Requires `NSAppleMusicUsageDescription` and `MPMediaQuery`. `MPMediaLibrary` **overlaps directly with the Apple Music Service** (returning both synced local tracks and Apple Music cloud/DRM tracks). Non-DRM local tracks expose an `ipod-library://` `assetURL`, which has known playback issues in `just_audio` ([Issue #1431](https://github.com/ryanheise/just_audio/issues/1431)); reliable playback of `MPMediaItem`s requires native `MPMusicPlayerController`, which is better suited to the Apple Music Service.
* **Recommended Flutter stack:** Avoid the archived **`on_audio_query`** (`2.9.0`, May 2023) due to AGP 8+ `namespace` build failures and iOS limitations. Use **`just_audio`** (`0.10.x`) + **`audio_service`** (`0.18.x`) for playback and system controls, **`audio_metadata_reader`** + **`file_picker`** for sandboxed/imported files, and a minimal custom `MethodChannel`/Pigeon bridge for Android `MediaStore` queries (or a maintained fork like `on_audio_query_pluse` / `on_audio_query_forked` if a pre-built wrapper is preferred).

---

## Findings

### Android: MediaStore, Permissions, Metadata, Artwork, and Playlists

#### 1. What "On-Device Files" Means on Android
On Android, user music stored in shared storage (e.g., `Music/`, `Downloads/`, SD card) is indexed by the OS into the **`MediaStore`** content provider (`MediaStore.Audio.Media.EXTERNAL_CONTENT_URI`) ([Android Developers](https://developer.android.com/media/platform/mediaplayer/resolver)). Apps query `MediaStore` rather than scanning raw filesystem paths, which aligns with Scoped Storage (introduced in Android 10 / API 29) ([Android Developers](https://developer.android.com/training/data-storage/shared/media)).

#### 2. Permissions by API Level
* **API ≤ 32 (Android 12L and below):** Requires `android.permission.READ_EXTERNAL_STORAGE` in `AndroidManifest.xml` ([Android Developers](https://developer.android.com/about/versions/13/behavior-changes-13)).
* **API 33+ (Android 13 through Android 16):** `READ_EXTERNAL_STORAGE` was replaced by granular media permissions; apps targeting API 33+ must declare and request **`android.permission.READ_MEDIA_AUDIO`** to read audio files created by other apps ([Android Developers](https://developer.android.com/about/versions/13/behavior-changes-13), [Android Developers](https://developer.android.com/reference/android/Manifest.permission)).
* **App-owned files (API 29+):** No storage permission is required to read or modify audio files stored inside the app's own sandbox ([Android Developers](https://developer.android.com/training/data-storage/shared/media)).
* *(Note: `READ_MEDIA_VISUAL_USER_SELECTED`, introduced in Android 14 for partial photo/video selection, applies to `READ_MEDIA_IMAGES` and `READ_MEDIA_VIDEO`; `READ_MEDIA_AUDIO` remains a single all-or-nothing audio permission through Android 16.)*

#### 3. Querying Audio, Metadata, and Embedded Artwork
* **Track queries:** Query `MediaStore.Audio.Media.EXTERNAL_CONTENT_URI` with a selection filter `IS_MUSIC != 0` to exclude ringtones, alarms, notifications, and voice recordings ([Android Developers](https://developer.android.com/reference/android/provider/MediaStore.Audio.AudioColumns)). Standard projected columns include `_ID`, `TITLE`, `ARTIST`, `ALBUM`, `DURATION`, and `DISPLAY_NAME`. Each track's playable URI is constructed via `ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)`.
* **Album artwork:** `MediaStore.Audio.Albums.ALBUM_ART` (direct file path) is deprecated/restricted under Scoped Storage on API 29+ ([Android Developers](https://developer.android.com/sdk/api_diff/29/changes/android.content.ContentResolver)). On API 29+, the official replacement is **`ContentResolver.loadThumbnail(albumUri, Size, null)`** executed on a background thread ([Android Developers](https://developer.android.com/reference/android/provider/BaseColumns)).
* **Direct tag/artwork extraction:** **`MediaMetadataRetriever.getEmbeddedPicture()`** extracts raw embedded picture bytes directly from an audio file ([Android Developers](https://developer.android.com/reference/kotlin/android/media/MediaMetadataRetriever)). Opening every track with `MediaMetadataRetriever` during list rendering causes UI lag, so `MediaStore` + `loadThumbnail()` is preferred for bulk browsing, with `MediaMetadataRetriever` (or `audio_metadata_reader`) reserved for on-demand/cached indexing.

#### 4. Playlists on Android
* **`MediaStore.Audio.Playlists` and `MediaStore.Audio.Playlists.Members` were officially deprecated in Android 12 (API level 31)** ([Android Developers](https://developer.android.com/about/versions/12/deprecations)). While kept for backward compatibility, Google no longer maintains them and officially recommends reading and saving playlists as standard **M3U files** instead (or storing them in app-local storage).

---

### iOS: Where Non-Apple-Music Audio Files Live, Overlap with Apple Music, and Tag Reading

Unlike Android, iOS does **not** have a shared media library database for arbitrary user files. Non-Apple-Music audio files can live in three distinct places:

#### 1. Files App / iCloud Drive / "On My iPhone" (User Import via Document Picker)
* Users can pick audio files from the iOS Files app or iCloud Drive via `UIDocumentPickerViewController` (exposed in Flutter by **`file_picker`**).
* iOS returns **security-scoped URLs** requiring `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()` ([Apple Developer](https://developer.apple.com/documentation/uikit/providing-access-to-directories)).
* In Flutter's `file_picker`, `pickFiles()` handles security-scoped access internally while reading/copying the picked file, whereas `getDirectoryPath()` drops the security-scoped token across the platform channel, causing `PathAccessException` if Dart tries to read/write that directory directly ([pub.dev](https://pub.dev/packages/file_picker)). Therefore, imported files should be **copied into Spindle's `Documents/` directory** (or managed via custom Swift security-scoped bookmarks).

#### 2. App's Own `Documents/` Folder with File Sharing
* Adding **`UIFileSharingEnabled = YES`** and **`LSSupportsOpeningDocumentsInPlace = YES`** to `Info.plist` exposes Spindle's `Documents/` directory in the iOS **Files** app (under *On My iPhone → Spindle*) and in **macOS Finder** when connected over USB ([Apple Developer — UIFileSharingEnabled](https://developer.apple.com/documentation/bundleresources/information-property-list/uifilesharingenabled), [Apple Developer — File Provider / Local Sharing](https://developer.apple.com/documentation/fileprovider)).
* Users can drag-and-drop MP3, M4A, FLAC, or WAV folders directly into Spindle's folder without any runtime permission prompt, and Dart (`dart:io`) has full read/write access inside `Documents/`.

#### 3. Songs Synced from a Computer in `MPMediaLibrary` (and Overlap with Apple Music)
* Songs synced from a Mac (Finder/Music app) or Windows (iTunes/Apple Devices) live in the system's **`MPMediaLibrary`**, queried via `MPMediaQuery`. This requires **`NSAppleMusicUsageDescription`** in `Info.plist` (missing it causes immediate termination) and `MPMediaLibrary.requestAuthorization` ([Apple Developer](https://developer.apple.com/documentation/mediaplayer)).
* **Direct overlap with the Apple Music Service:** `MPMediaLibrary` exposes **both** locally synced tracks **and** the user's Apple Music cloud/downloaded library ([Apple Developer](https://developer.apple.com/documentation/mediaplayer/mpmedialibrary)).
  * `MPMediaItem.hasProtectedAsset` is `true` for FairPlay DRM-protected Apple Music tracks ([Apple Developer](https://developer.apple.com/documentation/mediaplayer/mpmediaitem)).
  * `MPMediaItem.isCloudItem` is `true` for tracks in iCloud not downloaded locally ([Apple Developer](https://developer.apple.com/documentation/mediaplayer/mpmediaitem/isclouditem)).
  * `MPMediaItem.assetURL` returns `nil` for DRM/cloud-only tracks and an `ipod-library://` URL for unprotected local tracks ([Apple Developer](https://developer.apple.com/documentation/mediaplayer/mpmediaitem/asseturl)).
  * **Playback constraint:** `AVPlayer` / `just_audio` cannot play FairPlay DRM tracks, and even unprotected `ipod-library://` URLs have documented `just_audio` playback failures ([Issue #1431](https://github.com/ryanheise/just_audio/issues/1431)). Apple recommends `MPMusicPlayerController` for `MPMediaItem` collections ([Apple Developer](https://developer.apple.com/library/archive/documentation/Audio/Conceptual/iPodLibraryAccess_Guide/AboutiPodLibraryAccess/AboutiPodLibraryAccess.html)).

#### 4. Reading Tags and Embedded Artwork on iOS
* **For files in `Documents/`:** Pure-Dart **`audio_metadata_reader`** reads ID3v1/ID3v2 (MP3), `ilst` (MP4/M4A), Vorbis comments (FLAC, OGG/Opus), and RIFF/APEv2 (WAV/AIFF), plus embedded `pictures` (`Uint8List` + MIME type) ([pub.dev](https://pub.dev/packages/audio_metadata_reader), [pub.dev](https://pub.dev/packages/audio_metadata_reader)).
* **For `MPMediaLibrary` items:** Metadata (`title`, `artist`, `albumTitle`, `artwork`) comes from `MPMediaItem` properties via `MPMediaQuery`.

---

### Flutter Packages & Maintenance State

| Package | Role | Maintenance State | Key Notes / Caveats |
| :--- | :--- | :--- | :--- |
| **`on_audio_query`** (`2.9.0`) | Cross-platform library query | **Archived / Unmaintained** (last stable May 2023; `LucJosin/on_audio_query` is read-only) ([pub.dev](https://pub.dev/packages/on_audio_query/versions), [GitHub](https://github.com/LucJosin/on_audio_query/issues/162)) | Fails on AGP 8+ with `Namespace not specified` in `on_audio_query_android` ([GitHub Issues](https://github.com/LucJosin/on_audio_query/issues)). On iOS, wraps `MPMediaQuery` only (cannot see Files app or `Documents/`), with reported iOS 17+ query/artwork bugs ([GitHub](https://github.com/LucJosin/on_audio_query/issues)). Community forks exist (`on_audio_query_forked`, `on_audio_query_pluse`) ([pub.dev](https://pub.dev/packages/on_audio_query_forked), [pub.dev](https://pub.dev/packages/on_audio_query_pluse/versions)). |
| **`just_audio`** (`0.10.6`) | Audio playback | **Actively maintained** (Flutter `>= 3.27.0`, AGP 8.5.2 / AGP 9 `.kts` support) ([pub.dev changelog](https://pub.dev/packages/just_audio/changelog)) | `0.10.0` replaced `ConcatenatingAudioSource` with a new Playlist API and `errorStream`. On Android, plays `content://` URIs via ExoPlayer—**do not pass custom HTTP headers** or it routes through its local HTTP proxy and breaks `content://` permissions ([GitHub](https://github.com/ryanheise/just_audio/issues/1591)). On iOS, plays sandbox `file://` paths cleanly; fails/silents on some `ipod-library://` URIs ([Issue #1431](https://github.com/ryanheise/just_audio/issues/1431)). |
| **`audio_service`** (`0.18.19`) | Background playback & OS media controls | **Actively maintained** (AGP 9 `.kts` in `0.18.19`; iOS `setPlaybackState` & Android `stopForeground` fixes in `0.18.18`) ([pub.dev changelog](https://pub.dev/packages/audio_service/changelog)) | Wraps `just_audio` via `BaseAudioHandler` for lock screen, notification controls, headset buttons, Android Auto, and CarPlay ([pub.dev](https://pub.dev/packages/audio_service)). |
| **`audio_metadata_reader`** | Pure-Dart tag & artwork parser | **Maintained** ([pub.dev](https://pub.dev/packages/audio_metadata_reader)) | Parses MP3, MP4/M4A, FLAC, OGG/Opus, WAV/AIFF tags and embedded `pictures` (`getImage: true`). Pure Dart—no native channel overhead for sandboxed files. |
| **`file_picker`** | System file/folder picker | **Maintained** ([pub.dev](https://pub.dev/packages/file_picker)) | Safe for importing files via `pickFiles()` on iOS; `getDirectoryPath()` cannot be used with `dart:io` on iOS due to lost security scope. |

---

## Options and Trade-Offs

### 1. Android Library Querying: Custom Pigeon/MethodChannel vs. `on_audio_query` Forks
* **Custom `MediaStore` bridge (~100–150 lines of Kotlin):** Full control over `IS_MUSIC != 0` filtering, `ContentResolver.loadThumbnail()`, and AGP 8/9 compatibility with zero abandoned dependencies.
* **Community forks (`on_audio_query_pluse` / `on_audio_query_forked`):** Faster to drop in, but inherit `on_audio_query`'s artwork-over-platform-channel bottlenecks and uncertain long-term maintenance.

### 2. iOS On-Device Files Scope: Sandbox-Only vs. Sandbox + `MPMediaLibrary`
* **Sandbox-only (`Documents/` + File Sharing + `file_picker` import) (Recommended):** Clean separation from Apple Music; works identically across MP3, M4A, FLAC, OGG/Opus, and WAV; plays reliably via `just_audio` + `audio_service`; requires no `NSAppleMusicUsageDescription` permission. Trade-off: users must copy/sync files via Files app, iCloud Drive, or Finder File Sharing rather than Finder's Music sync tab.
* **Including `MPMediaLibrary` synced songs:** Surfaces tracks synced via Finder/Music app, but blurs the boundary with the Apple Music Service, requires filtering out `hasProtectedAsset == true` and `isCloudItem == true`, and risks `ipod-library://` playback failures in `just_audio`.

---

## Risks and Unknowns

* **`just_audio` + `ipod-library://` on modern iOS:** GitHub [Issue #1431](https://github.com/ryanheise/just_audio/issues/1431) documents silent playback and `AVAudioSession` errors for `ipod-library://` URIs. If Spindle wants to support Finder-synced non-DRM tracks in On-Device Files, a hands-on prototype on a physical iPhone is needed to test whether `just_audio` `0.10.6` plays `ipod-library://` reliably or if those tracks must be delegated to `MPMusicPlayerController` (or copied/exported).
* **ExoPlayer codec sniffing on Android `content://` URIs:** If a `MediaStore` `content://` URI lacks a clear file extension or has unusual metadata, ExoPlayer may fail to select a decoder; this should be tested with MP3, M4A, FLAC, and Opus files on a physical Android device.
* **Large-library indexing speed with `audio_metadata_reader`:** Parsing `getImage: true` on thousands of files in iOS `Documents/` on first launch could be slow if not run in a background Dart `Isolate` and cached (e.g., extracted thumbnails + SQLite/Drift index).

---

## Sources

* Android Developers — Granular media permissions (`READ_MEDIA_AUDIO`): https://developer.android.com/about/versions/13/behavior-changes-13#granular-media-permissions
* Android Developers — Storage / MediaStore overview & `MediaStore.Audio.Media`: https://developer.android.com/training/data-storage/shared/media
* Android Developers — `MediaStore.Audio.Playlists` deprecation (API 31): https://developer.android.com/reference/android/provider/MediaStore.Audio.Playlists
* Android Developers — `ContentResolver.loadThumbnail`: https://developer.android.com/reference/android/content/ContentResolver#loadThumbnail(android.net.Uri,%20android.util.Size,%20android.os.CancellationSignal)
* Android Developers — `MediaMetadataRetriever.getEmbeddedPicture`: https://developer.android.com/reference/android/media/MediaMetadataRetriever#getEmbeddedPicture()
* Apple Developer — `MPMediaLibrary` & `NSAppleMusicUsageDescription`: https://developer.apple.com/documentation/mediaplayer/mpmedialibrary
* Apple Developer — `MPMediaItem.assetURL`, `hasProtectedAsset`, `isCloudItem`: https://developer.apple.com/documentation/mediaplayer/mpmediaitem
* Apple Developer — `MPMusicPlayerController`: https://developer.apple.com/documentation/mediaplayer/mpmusicplayercontroller
* Apple Developer — `UIFileSharingEnabled` & `LSSupportsOpeningDocumentsInPlace`: https://developer.apple.com/documentation/bundleresources/information-property-list/uifilesharingenabled
* pub.dev — `just_audio` & changelog (`0.10.0`–`0.10.6`): https://pub.dev/packages/just_audio/changelog
* GitHub — `ryanheise/just_audio` Issue #1431 (`ipod-library://`): https://github.com/ryanheise/just_audio/issues/1431
* pub.dev — `audio_service` (`0.18.19`): https://pub.dev/packages/audio_service
* pub.dev — `on_audio_query` (`2.9.0`) & GitHub archive/issues: https://pub.dev/packages/on_audio_query and https://github.com/LucJosin/on_audio_query/issues
* pub.dev — Community forks: https://pub.dev/packages/on_audio_query_forked and https://pub.dev/packages/on_audio_query_pluse
* pub.dev — `audio_metadata_reader`: https://pub.dev/packages/audio_metadata_reader
* pub.dev — `file_picker`: https://pub.dev/packages/file_picker

> Research findings for [#3](https://github.com/beast0686/Spindle/issues/3). Throwaway branch, never merged. Written by a Gemini Hydrogen (medium) agent on 2026-12-21; verify before relying on it.

# Apple Music in a Sideloaded Flutter App (iOS & Android)

## Answer

- **iOS — Full Tier achievable with a free Apple ID (High confidence):** Use Apple's `MediaPlayer` framework (`MPMediaLibrary`, `MPMediaQuery`, `MPMusicPlayerController`) bridged to Flutter via a **custom Swift platform channel (`MethodChannel` / `EventChannel`)**. It requires only `NSAppleMusicUsageDescription` in `Info.plist`—no paid Apple Developer Program and no MusicKit entitlement ([Apple MediaPlayer docs](https://developer.apple.com/documentation/mediaplayer/displaying-a-media-picker-from-your-app)). By contrast, **MusicKit for Swift** requires a paid Apple Developer Program ($99/year) to provision the MusicKit App Service capability and is **blocked** on a free Personal Team ([Apple Developer Forums / MusicKit setup](https://developer.apple.com/forums/tags/entitlements?page=9)).
- **Android — Full Tier requires a paid Apple Developer Program ($99/year); Free accounts are limited to Remote Tier (High confidence):**
  - **Paid Apple Developer ($99/yr) → Full Tier:** Use **MusicKit for Android** (`musickitauth` + `mediaplayback` AARs, or the `music_kit` Flutter plugin) for user sign-in (`Music-User-Token`) and native in-app streaming (`MediaPlayerController`), paired with direct HTTP calls from Dart to the **Apple Music API** (`/v1/me/library/...`) for library browsing ([Apple MusicKit](https://developer.apple.com/musickit/), [User Authentication for MusicKit](https://developer.apple.com/documentation/applemusicapi/user-authentication-for-musickit)). No Spindle backend server is needed if the developer generates/embeds their own ES256-signed Developer Token JWT locally.
  - **Free Apple ID / No Apple Developer Program → Remote Tier only:** There is **no** official free-account path to obtain an Apple Music Developer Token (even MusicKit JS requires one) ([Apple Music API / MusicKit JS](https://developer.apple.com/musickit/web/?path=/story/get-started--page)). On Android, a free-account build can only reach **Remote Tier** by using `NotificationListenerService` + `MediaSessionManager` to read metadata and send transport controls (`play`/`pause`/`skip`) to the official Apple Music Android app (`com.apple.android.music`).

---

## Findings

### iOS

#### 1. `MediaPlayer` (`MPMediaLibrary` + `MPMusicPlayerController`)
- **Capabilities & Free Apple ID:** `MPMediaLibrary` and `MPMusicPlayerController` are standard sandboxed iOS APIs that do not require special server-backed entitlements or a paid Apple Developer Program membership; they run on physical devices under Xcode's free Personal Team (subject to the 7-day sideload re-signing limit) ([Apple MediaPlayer docs](https://vertexaisearch.cloud.google.com/grounding-api-redirect/AUZIYQomidhSCGVbYqGRlD8kX-kOAaTqFoo4gFocZWIXZjh8aqxHX1VEo4uSx4YVudt5NQ2VdXd-HyO0rBaL_U61sMqAWwwzP4r7eNbMrzDI0w-QLMIQQsPbE9tPntvADItAvIqbUE0786ukfoNOw==)). The only mandatory configuration is `NSAppleMusicUsageDescription` in `Info.plist` (omitting it causes an immediate crash) and calling `MPMediaLibrary.requestAuthorization(_:)` at runtime ([Apple `NSAppleMusicUsageDescription`](https://developer.apple.com/documentation/mediaplayer/playing-audio-using-the-built-in-music-player)).
- **Library Browsing (Full Tier within user's library):** `MPMediaQuery` (e.g., `MPMediaQuery.songs()`, albums, artists, playlists) queries the user's on-device and iCloud/Apple Music library ([Apple `MPMediaQuery`](https://developer.apple.com/documentation/mediaplayer/mpmediaquerysection)). Note that `MPMediaQuery` only browses items *added to the user's library*—it cannot search the broader Apple Music catalog.
- **Cloud-Only Tracks & Playback Controllers:**
  - Cloud-only Apple Music tracks (not downloaded locally) have `assetURL == nil`, so `AVPlayer` cannot play them, and passing a raw `MPMediaItemCollection` to `setQueue(with:)` can fail for undownloaded cloud items ([Apple `MPMusicPlayerController`](https://developer.apple.com/documentation/mediaplayer/mpmusicplayercontroller)). Instead, using `MPMusicPlayerStoreQueueDescriptor(storeIDs:)` with each item's `MPMediaItemPropertyPlaybackStoreID` followed by `prepareToPlay(completionHandler:)` streams cloud tracks directly ([Stack Overflow / StoreQueueDescriptor](https://stackoverflow.com/questions/46022373/mpmusicplayercontroller-setqueuewithstoreids-playing-index)).
  - `MPMusicPlayerController.systemMusicPlayer` delegates playback to the built-in iOS Music app, so background playback works automatically ([Apple `MPMusicPlayerController`](https://vertexaisearch.cloud.google.com/grounding-api-redirect/AUZIYQGDNM2r8l6FjkQlCOI6_5p5RbIu6r10iVvQ_i3m79Da54aN4tsNLPO31gyjvv821N7E0jteb5v8VPN4ZXwWmURY-TCpZ4l7GcL5X_uSMdea-S-Yx9Bs5zudjXBaIzlce7aNeK7lBqbzaWmnLjJ5lwt4boP3-B-3mH1PRmB-7UYs1Smhvw=)).
  - `MPMusicPlayerController.applicationQueuePlayer` plays isolated inside Spindle with finer queue transaction control, but stops on backgrounding unless `UIBackgroundModes` (`audio`) and `AVAudioSession` (`.playback`) are configured ([Apple `applicationQueuePlayer`](https://developer.apple.com/documentation/mediaplayer/mpmusicplayercontroller/applicationqueueplayer)).

#### 2. `MusicKit` for Swift (iOS 15+)
- **Paid Account Requirement:** `MusicKit` for Swift (`ApplicationMusicPlayer`, `MusicLibrary`, `MusicCatalogSearchRequest`) requires enabling the **MusicKit** App Service capability on an explicit App ID in *Certificates, Identifiers & Profiles*, which is restricted to paid **Apple Developer Program ($99/year)** memberships and fails to provision under a free Personal Team ([Apple Developer Forums](https://developer.apple.com/forums/tags/entitlements?page=9), [Apple MusicKit Capabilities](https://developer.apple.com/documentation/musickit/using-musickit-to-integrate-with-apple-music)).

#### 3. Reaching iOS APIs from Flutter
- **Custom Platform Channel (Recommended):** A thin Swift `MethodChannel` / `EventChannel` in `ios/Runner/` wrapping `MPMediaLibrary`, `MPMediaQuery`, and `MPMusicPlayerController` (reusing the Swift reference app's logic) avoids external plugin rot and works with a free Apple ID.
- **`playify` (`pub.dev`):** [playify](https://pub.dev/packages/playify) (v2.2.1) wraps iOS `MediaPlayer` for library browsing and playback, but its GitHub repository ([iberatkaya/playify](https://github.com/iberatkaya/playify)) has had no commits for ~4 years, creating maintenance/Xcode compatibility risk.
- **`music_kit` (`pub.dev`):** [music_kit](https://pub.dev/packages/music_kit) (v1.3.0, published Feb/Mar 2025) delegates iOS/macOS to `music_kit_darwin`, which wraps **MusicKit for Swift** (iOS 15+) and therefore requires a paid Apple Developer account for iOS provisioning ([pub.dev `music_kit_darwin`](https://pub.dev/packages/music_kit_darwin)).

---

### Android

#### 1. MusicKit for Android SDK Status
- **Distribution & Maintenance:** Apple distributes MusicKit for Android solely as raw `.aar` binaries—`musickitauth-release-1.1.2.aar` and `mediaplayback-release-1.1.1.aar`—via the Apple Developer portal rather than a public Maven repository ([Apple MusicKit Android](https://developer.apple.com/forums/tags/musickit?page=3)). While not officially deprecated, the binaries date back to ~2021 and are in stagnant/legacy maintenance, requiring workarounds on modern Android (e.g., `allowNativeHeapPointerTagging="false"` and `<queries>` manifest declarations) ([GitHub / MusicKit Android issues](https://github.com/deveshrai/Foldman/blob/main/README.md)).

#### 2. Developer Token & Paid Account Requirement
- **Strict Paid Requirement:** Both the Apple Music API and MusicKit for Android require an ES256-signed **Developer Token** (JWT) created with a 10-character Team ID and a `.p8` MusicKit private key from *Certificates, Identifiers & Profiles* ([Apple Music API Token docs](https://developer.apple.com/documentation/applemusicapi/generating-developer-tokens)). This requires an active **paid Apple Developer Program ($99/year)** membership.
- **No Backend Required for Self-Builders:** Because each Spindle builder registers their own credentials and sideloads their own APK, the developer can generate a Developer Token JWT locally (valid up to 6 months) and bundle/configure it in their personal build without running a backend server.

#### 3. User-Token Sign-In & Apple Music App Dependency
- **Auth Flow:** User sign-in uses `com.apple.android.sdk.authentication.AuthIntentBuilder` / `AuthenticationManager`, returning a `Music-User-Token` inside `TokenResult` ([Apple `AuthIntentBuilder`](https://developer.apple.com/musickit/android/com/apple/android/sdk/authentication/AuthIntentBuilder.html)).
- **Requires Official App Installed:** `AuthIntentBuilder` delegates to the official **Apple Music Android app (`com.apple.android.music`)**; on Android 11+ (API 30+), the app's `AndroidManifest.xml` must declare `<queries><package android:name="com.apple.android.music" /></queries>`, otherwise the SDK cannot see the installed app and redirects users to Google Play ([Stack Overflow / Android 11 queries](https://stackoverflow.com/questions/72824625/apple-musickit-sdk-in-android)). Users without the Apple Music app installed are prompted to install it from the Play Store.

#### 4. Library Access via Apple Music API
- **Full Tier Browsing:** Once the app holds both the Developer Token (`Authorization: Bearer ...`) and Music User Token (`Music-User-Token: ...`), Dart code can query `https://api.music.apple.com/v1/me/library/playlists`, albums, artists, and songs directly over HTTPS ([Apple Music API Library endpoints](https://developer.apple.com/documentation/applemusicapi/get-all-library-playlists)).

#### 5. Playback Engine & Background / Lock-Screen Behaviour
- **In-App Native Playback:** `MediaPlayerControllerFactory.createLocalController(context, tokenProvider)` instantiates a native Java/Kotlin `MediaPlayerController` (`com.apple.android.music.playback.controller`) that streams and decodes Apple Music catalog/library tracks directly inside Spindle's process (not via a WebView) ([Apple `MediaPlayerControllerFactory`](https://developer.apple.com/musickit/android/com/apple/android/music/playback/controller/MediaPlayerControllerFactory.html)).
- **Background & Lock-Screen Controls:** `MediaPlayerController` does **not** automatically provide an Android foreground service or system media notification; the Android native layer must host it inside a foreground `Service` (`foregroundServiceType="mediaPlayback"`), bridge `MediaPlayerController.Listener` callbacks to an Android `MediaSession` (`androidx.media3.session.MediaSessionService` or `MediaSessionCompat`) for lock-screen/Bluetooth/notification controls, and handle `AudioManager` audio focus ([Android MediaSessionService docs](https://developer.android.com/media/media3/session/background-playback)).

#### 6. Free-Account Path & Flutter Plugin Options on Android
- **No Free-Account Full Tier:** Neither MusicKit for Android nor MusicKit JS works without a paid Apple Developer Program Developer Token ([Apple Music API / MusicKit JS](https://developer.apple.com/musickit/web/?path=/story/get-started--page)).
- **Free-Account Remote Tier Fallback:** A sideloaded APK can implement a `NotificationListenerService` and query `MediaSessionManager.getActiveSessions()` for package `com.apple.android.music` to read `MediaMetadata` (title, artist, album art) and send `MediaController.TransportControls` commands (play, pause, skip) ([Stack Overflow / MediaSessionManager](https://stackoverflow.com/questions/79575384/getting-information-about-currently-playing-media-on-android)). Because `BIND_NOTIFICATION_LISTENER_SERVICE` is only restricted by Play Store policy (not by Android OS for sideloaded APKs), the user only needs to grant Notification Access in Android Settings.
- **Flutter Plugin (`music_kit`):** [music_kit](https://pub.dev/packages/music_kit) (v1.3.0, updated Feb/Mar 2025) supports Android by pulling community-mirrored MusicKit AARs via JitPack (`jitpack.io`) and exposing `initialize(developerToken, musicUserToken: ...)` and playback controls ([pub.dev `music_kit`](https://pub.dev/packages/music_kit)).

---

## Options and trade-offs

| Platform | Route | Tier | Paid Apple Dev ($99/yr)? | Pros | Cons / Trade-offs |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **iOS** | Custom Swift Platform Channel (`MediaPlayer`) | **Full** (user library) | **No** (works with free Apple ID) | Reuses Swift reference logic; zero third-party plugin rot; `systemMusicPlayer` gives free background playback | 7-day sideload re-signing with free Apple ID; no global catalog search; cloud tracks need `MPMusicPlayerStoreQueueDescriptor` |
| **iOS** | `music_kit` plugin / MusicKit for Swift | **Full** (+ catalog) | **Yes** | Modern Swift API + catalog search; maintained (`1.3.0` in 2025) | Blocked on free Apple ID Personal Team |
| **Android** | MusicKit for Android (`music_kit` or custom channel) + Apple Music REST API | **Full** (+ catalog) | **Yes** | Native in-app streaming + full library browsing via REST API; no Spindle backend needed | Requires $99/yr Apple Dev account; legacy 2021 `.aar` SDK; requires Apple Music app installed for auth; needs custom `MediaSessionService` for background/lock-screen |
| **Android** | Custom Kotlin `NotificationListenerService` + `MediaSessionManager` | **Remote** | **No** | Works with zero Apple Developer credentials; controls official Apple Music app | No library browsing; requires user to enable Notification Access in Android Settings |

---

## Risks and unknowns

1. **Android `music_kit` background/lock-screen completeness (Needs hands-on prototype):** Public pub.dev docs confirm `music_kit` (`1.3.0`) wraps Android MusicKit playback, but do not verify whether its Android implementation wraps `MediaPlayerController` in a modern Android 14–16 `Media3` `MediaSessionService` with `mediaPlayback` foreground service type, or if Spindle will need a custom Kotlin platform channel for reliable lock-screen/background audio.
2. **MusicKit for Android `.aar` compatibility on Android 15/16+ (Needs hands-on prototype):** Because Apple's `.aar` binaries (`1.1.2` / `1.1.1`) have not been updated since ~2021, native library loading (`allowNativeHeapPointerTagging="false"`) and `AuthIntentBuilder` handshakes with current versions of the `com.apple.android.music` APK must be tested on a physical Android device.
3. **JitPack mirror trust/availability:** `music_kit` on Android relies on JitPack-hosted mirrors of Apple's proprietary `.aar` files rather than official Apple Maven artifacts; for reproducibility and security, downloading the `.aar` files directly from Apple Developer and referencing them locally in `libs/` is safer if using a custom channel.
4. **iOS `MPMediaQuery` + `MPMusicPlayerStoreQueueDescriptor` edge cases:** Mixing downloaded local files (which may lack `MPMediaItemPropertyPlaybackStoreID`) and cloud-only Apple Music tracks in the same queue requires explicit fallback handling in Swift, which should be checked against `./swift-reference/` and tested on a physical iPhone.

---

## Sources

- Apple Developer — MusicKit Overview: https://developer.apple.com/musickit/
- Apple Developer — User Authentication for MusicKit: https://developer.apple.com/documentation/applemusicapi/user-authentication-for-musickit
- Apple Developer — MusicKit for Android (`AuthIntentBuilder`, `MediaPlayerControllerFactory`, `com.apple.android.music.playback`): https://developer.apple.com/musickit/android/index.html?com/apple/android/music/playback/model/MediaItemType.html
- Apple Developer — Generating Developer Tokens (`ES256` JWT, `.p8` key): https://developer.apple.com/documentation/applemusicapi/generating-developer-tokens
- Apple Developer — `MPMusicPlayerController` & `MPMediaLibrary` (`NSAppleMusicUsageDescription`): https://developer.apple.com/documentation/mediaplayer
- Apple Developer Forums — MusicKit capability on Personal Team / Free Apple ID: https://developer.apple.com/forums/tags/entitlements?page=9
- pub.dev — `music_kit` (v1.3.0) & `music_kit_darwin`: https://pub.dev/packages/music_kit
- pub.dev — `playify` (v2.2.1): https://pub.dev/packages/playify
- GitHub — `iberatkaya/playify`: https://github.com/iberatkaya/playify
- Android Developers — `MediaSessionService` (`androidx.media3`): https://developer.android.com/media/media3/session/background-playback
- Stack Overflow — Android 11 `<queries>` for `com.apple.android.music` in `AuthIntentBuilder`: https://stackoverflow.com/questions/72824625/apple-musickit-sdk-in-android
- Stack Overflow — `NotificationListenerService` + `MediaSessionManager` for `com.apple.android.music`: https://stackoverflow.com/questions/79575384/getting-information-about-currently-playing-media-on-android

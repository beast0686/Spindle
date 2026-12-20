> Research findings for [#4](https://github.com/beast0686/Spindle/issues/4). Throwaway branch, never merged. Written by a Gemini Hydrogen (medium) agent on 2026-12-21; verify before relying on it.

# YouTube Music Integration Feasibility for Spindle (iOS & Android)

## Answer

- **iOS (Full Tier — Unofficial Only; High Maintenance Risk):** Achievable via **unofficial InnerTube library browsing** (`ytmusicapi_dart` or `dart_ytmusic_api` with WebView-captured browser cookies or user-supplied TV OAuth) paired with **unofficial audio stream extraction** (`youtube_explode_dart` + `just_audio` / `audio_service`). Confidence: **High** that it is technically possible on sideloaded iOS; **Medium** on long-term reliability without frequent patching against YouTube's PO-token / `403` defenses.
- **iOS (Remote Tier — Not Achievable):** **Not possible** on non-jailbroken sideloaded iOS. No public iOS API can read or control the YouTube Music app's playback, and private `MediaRemote` entitlements are blocked by iOS code-signing (AMFI) and `mediaremoted`. Only one-way deep links (`youtubemusic://`) work. Confidence: **High**.
- **Android (Full Tier — Unofficial Only; High Maintenance Risk):** Same **unofficial InnerTube + stream extraction** route as iOS. Confidence: **High** on technical feasibility; **Medium** on ongoing stability.
- **Android (Remote Tier — Official OS APIs; Low Risk, Limited Scope):** Achievable via Android's `MediaSessionManager` + `NotificationListenerService` (requires user-granted Notification Access). Gives now-playing metadata and transport controls (`play`, `pause`, `next`, `previous`, `seek`), but **no library browsing** and **no upcoming queue** access. Confidence: **High**.
- **Official YouTube APIs (Data API v3 + IFrame Player):** **Cannot reach Full Tier or Remote Tier.** Data API v3 lacks YouTube Music saved albums, subscribed artists, and direct playback; IFrame/WebView playback is restricted by policy and OS background suspension to foreground-only video. Confidence: **High**.

---

## Findings

### 1. Official Google / YouTube APIs (iOS & Android)

- **No public YouTube Music API:** Google does not offer a dedicated public YouTube Music API for third-party apps to browse the YouTube Music catalog, user music libraries, or control music playback ([Google Developers – YouTube](https://developers.google.com/youtube)).
- **YouTube Data API v3 (Library Gaps):**
  - Supports OAuth 2.0 user authorization with a default quota of **10,000 units/day** (`playlists.list`, `playlistItems.list`, and `videos.list` cost **1 unit**; write/rating calls like `videos.rate` cost **50 units**) ([YouTube Data API Docs – Playlists/Videos](https://developers.google.com/youtube/v3/docs)).
  - Can read standard user playlists (`playlists.list` with `mine=true`), playlist items, and liked videos (`videos.list` with `myRating=like`), as well as channel subscriptions (`subscriptions.list`) ([YouTube Data API Docs – Playlists](https://developers.google.com/youtube/v3/docs/playlists/list); [MusicAPI Overview](https://musicapi.com/blog/youtube-music-api-2026-developer-access-endpoints-integration)).
  - **Does not expose** YouTube Music saved albums, subscribed music artists, or reliable direct access to the YouTube Music "Liked Music" (`LM`) container, and provides **no audio streaming or playback endpoints** ([MusicAPI Overview](https://musicapi.com/blog/youtube-music-api-2026-developer-access-endpoints-integration)).
- **YouTube IFrame Player API & Background Playback Rules:**
  - **Policy prohibition:** The YouTube API Services Developer Policies prohibit developers from separating, isolating, or modifying audio/video components and prohibit any **background player** ("a player that is not displayed in the page, tab, or screen that the user is viewing") ([YouTube API Services Developer Policies](https://developers.google.com/youtube/terms/developer-policies)).
  - **Technical limitation:** Flutter WebView wrappers (`youtube_player_flutter`, `youtube_player_iframe`) rely on `WKWebView` (iOS) and Android `WebView`, both of which suspend or throttle media playback and JavaScript timers when backgrounded or screen-locked ([pub.dev – youtube_player_flutter](https://pub.dev/packages/youtube_player_flutter)). Embedded IFrame playback does not grant YouTube Premium background audio.

### 2. Unofficial Routes: InnerTube Library Access & Stream Extraction (iOS & Android)

#### A. Library Access via InnerTube (`music.youtube.com`)
- **Python reference (`ytmusicapi`):** `sigma67/ytmusicapi` emulates `music.youtube.com` InnerTube endpoints to expose liked songs (`get_liked_songs`), playlists, saved albums (`get_library_albums`), and artists (`get_library_subscriptions`) ([github.com/sigma67/ytmusicapi](https://github.com/sigma67/ytmusicapi)).
- **2024–2026 OAuth breakage history:** Since **November 2024**, `ytmusicapi` OAuth requires users to create their own Google Cloud Console project, enable YouTube Data API v3, and create a **TVs and Limited Input devices** OAuth client ID/secret ([ytmusicapi ReadTheDocs](https://ytmusicapi.readthedocs.io/en/stable/setup/oauth.html)). Even with this setup, server-side Google changes have caused `400 Bad Request` / `401` token-exchange errors, and OAuth cannot access uploaded songs ([ytmusicapi Issues](https://github.com/sigma67/ytmusicapi/discussions/682); [ytmusicapi Auth Limitations](https://ytmusicapi.readthedocs.io/en/stable/setup/index.html)).
- **Browser / Cookie Auth:** Capturing authenticated headers (`cookie` including `__Secure-3PAPISID`, `x-goog-authuser`) from a logged-in `music.youtube.com` session (e.g., via an in-app WebView on login) bypasses TV OAuth restrictions and supports all library features, though cookies invalidate if the user logs out or Google rotates the session ([ytmusicapi Browser Auth](https://ytmusicapi.readthedocs.io/en/stable/setup/browser.html)).
- **Dart / Flutter Packages:**
  - `ytmusicapi_dart` (reached `2.x` and `3.0.0-rc.1` in late 2026): Port inspired by `ytmusicapi` with `auth/browser`, `auth/oauth`, `mixins/playlists`, and `mixins/library` ([pub.dev/packages/ytmusicapi_dart](https://pub.dev/packages/ytmusicapi_dart)).
  - `dart_ytmusic_api` (`1.3.x` mid-2026): Port of `ts-npm-ytmusic-api`, initialized with a `cookies` string for search, albums, artists, and playlists ([pub.dev/packages/dart_ytmusic_api](https://pub.dev/packages/dart_ytmusic_api)).

#### B. Audio Stream Extraction & Native Background Playback
- **Playback Architecture:** Extracted audio stream URLs are passed to `just_audio` + `audio_service` with `UIBackgroundModes: audio` in iOS `Info.plist` and a media foreground service in Android `AndroidManifest.xml` ([pub.dev – just_audio](https://pub.dev/packages/kd_youtube_background_audio)).
- **Dart Extraction (`youtube_explode_dart`):** `youtube_explode_dart` (v3.1.0, May 2026) resolves YouTube stream manifests without an official API key ([pub.dev/packages/youtube_explode_dart](https://pub.dev/packages/youtube_explode_dart); [FlutterGems](https://fluttergems.dev/packages/youtube_explode_dart/)).
- **2024–2026 Breakage History (PO Tokens, SABR, 403s):**
  - YouTube increasingly enforces **Proof of Origin (PO) tokens** and **SABR** (server-side adaptive bitrate streaming on `web`) for Google Video Server (GVS) stream requests; without valid client attestation, GVS returns **`HTTP 403 Forbidden`** or truncates streams after ~1 MB ([yt-dlp PO Token Guide](https://github.com/yt-dlp/yt-dlp/wiki/Po-Token-Guide); [OuterTune Issues](https://github.com/maxrave-dev/SimpMusic/issues/1378)).
  - `yt-dlp` mitigates this via client rotation (`tv`, `web_embedded`) and external PO-token providers (`bgutil-ytdlp-pot-provider`) ([yt-dlp Wiki](https://github.com/yt-dlp/yt-dlp/wiki/Extractors/896d9b3f2e33e5b7029a5495b54ede2d5e55527c)).
  - `youtube_explode_dart` lacks a built-in native PO-token generator and has experienced recurring `403` issues (e.g., Issue `#386`) requiring library updates ([github.com/Hexer10/youtube_explode_dart/issues](https://github.com/Hexer10/youtube_explode_dart/issues)). Similarly, open-source YouTube Music apps (`OuterTune`, `SimpMusic`, `Harmony-Music`—which ended official releases at `v1.12.2` in Dec 2025) have required ongoing patches to rotate InnerTube client IDs (`ANDROID_VR`, `IOS`, `VISIONOS`) and extract tokens via WebView ([Harmony-Music Releases](https://github.com/anandnet/Harmony-Music/releases); [OuterTune PR/Issue](https://github.com/OuterTune/OuterTune/issues/1283)).
- **Signing in with a Premium Account:**
  - Passing authenticated cookies to `youtube_explode_dart` (via a custom `HttpClient`) or `yt-dlp` can unlock Premium 256kbps Opus (`itag 774`) only if paired with a valid PO token/client signature; otherwise YouTube falls back to free streams (`itag 251`/`140`) or invalidates stale cookies ([yt-dlp Issue](https://github.com/yt-dlp/yt-dlp/issues/14848); [youtube_explode_dart Issue](https://github.com/Hexer10/youtube_explode_dart/issues/111)).

### 3. Remote Control of the Official YouTube Music App

- **Android (`MediaSessionManager` + `NotificationListenerService`):**
  - `MEDIA_CONTENT_CONTROL` is restricted to system/privileged apps, but any sideloaded app implementing a `NotificationListenerService` (with user-granted Notification Access) can call `MediaSessionManager.getActiveSessions(componentName)` and filter for `com.google.android.apps.youtube.music` ([Android MediaSessionManager](https://android.googlesource.com/platform/frameworks/base/+/73e23e2/media/java/android/media/session/MediaSessionManager.java); [StackOverflow](https://stackoverflow.com/questions/79575384/getting-information-about-currently-playing-media-on-android)).
  - **Capabilities:** Reads `MediaMetadata` (title, artist, album, duration, artwork) and `PlaybackState`, and sends `MediaController.TransportControls` (`play`, `pause`, `skipToNext`, `skipToPrevious`, `seekTo`) ([StackOverflow](https://stackoverflow.com/questions/79575384/getting-information-about-currently-playing-media-on-android)).
  - **Hard Limits:** YouTube Music does not expose its upcoming queue via `MediaController.getQueue()`, and its `MediaBrowserService` validates calling package signatures in `onGetRoot()` (allowlisting Google-signed apps like Android Auto/Assistant and returning `null` to third-party apps) ([YouTube Music MediaBrowserService Analysis](https://github.com/malashhab/F-Auto)).
- **iOS (No Remote Control Possible):**
  - Public `MPMusicPlayerController.systemMusicPlayer` controls only Apple's Music app; `MPNowPlayingInfoCenter` and `MPRemoteCommandCenter` only publish and handle commands for Spindle's own audio ([Apple Developer – MPMusicPlayerController](https://developer.apple.com/documentation/mediaplayer/mpmusicplayercontroller)).
  - Apple's private `MediaRemote.framework` requires entitlements (`com.apple.mediaremote.send-commands`, `com.apple.mediaremote.set-now-playing-app`, `com.apple.mediaremote.set-playback-state`) that cannot be included in a non-jailbroken sideloading provisioning profile; AMFI refuses to launch binaries with unauthorized entitlements and `mediaremoted` rejects unprivileged callers ([NewOSXBook](https://newosxbook.com/ent.php?osVer=iOS18&exec=mediaremoted); [StackOverflow](https://stackoverflow.com/questions/70459139/ignoring-setplaybackstate-because-application-does-not-contain-entitlement-com-a)).
  - Only fire-and-forget app/track launching via `youtubemusic://` or `https://music.youtube.com/...` Universal Links is possible ([URL Scheme Reference](https://gist.github.com/esprengle/d73c9e7a3757741a3860990fac8cd7d5)).

### 4. Terms of Service Risk (Sideload-Only)

- **Unofficial InnerTube + Stream Extraction:** Violates YouTube's Terms of Service prohibitions against circumventing security-related features and accessing the Service via automated means without prior written permission ([YouTube Terms of Service](https://www.youtube.com/static?template=terms)). Because Spindle is sideload-only (no App Store / Play Store review) and has no central backend (requests come from each user's residential IP), there is no store-takedown bottleneck, but users face **account/session risk** (captcha prompts, cookie invalidation, or potential account warnings/locks if automated stream requests are flagged).
- **Android `MediaSession` Remote Control:** Uses standard, documented Android OS APIs locally on-device; **zero YouTube ToS risk**.

---

## Options and Trade-offs

| Option | Platforms | Tier | Auth / Setup | Reliability & Breakage Risk | ToS / Account Risk |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1. Unofficial InnerTube + `youtube_explode_dart` + `just_audio`** | iOS & Android | **Full** | In-app WebView login (cookie capture) or user TV OAuth (`ytmusicapi_dart`) | **Medium–Low:** Library browsing is fairly stable; stream extraction breaks periodically on YouTube PO-token / cipher / `403` updates | **High ToS violation;** moderate account risk if Premium cookies are sent to GVS stream endpoints |
| **2. Hybrid: InnerTube Library + Unauthenticated Stream Extraction** | iOS & Android | **Full** | WebView cookies for library only; **unauthenticated** stream extraction | **Medium–Low:** Same `403`/PO-token breakage risk on streams; capped at free-tier audio (`itag 251`/`140`), no `774` | **High ToS violation** for extraction, but *Inference:* lower risk to user's Google account since cookies aren't sent to GVS |
| **3. Android `MediaSessionManager` + `NotificationListenerService`** | Android only | **Remote** (no library/queue) | User grants Notification Access in Android Settings | **High:** Standard Android API, stable across YouTube Music updates | **None** |
| **4. Official Data API v3 + IFrame Player** | iOS & Android | **None** (foreground video playlists only) | Google Cloud OAuth (`youtube.readonly`) | **High** for foreground, **broken** for background audio | **Compliant** (if player stays visible; violates policy if hidden/backgrounded) |

---

## Risks and Unknowns

1. **PO-Token Enforcement on Residential IPs (Needs Prototype):** It could not be verified from documentation alone whether `youtube_explode_dart` v3.1.0 currently extracts audio streams reliably on residential mobile IPs without an external PO-token generator, or if a `WKWebView`/Android `WebView` JS bridge is needed to mint PO tokens on-device (which would add significant complexity without a backend).
2. **`ytmusicapi_dart` Auth Stability (Needs Prototype):** `ytmusicapi_dart` (`3.0.0-rc.1`) lists auth modules as having varying test status; hands-on testing is needed to confirm whether its browser-cookie and TV OAuth flows currently work against `music.youtube.com` without hitting `400`/`401` errors.
3. **Premium Audio (`itag 774`) & Account Safety (Needs Prototype):** *Inference:* Sending Premium cookies only to `music.youtube.com` InnerTube browse endpoints (for library) while extracting public audio unauthenticated may reduce Google account lock/captcha risk compared to sending cookies to GVS stream URLs—this trade-off should be tested if Option 1 vs Option 2 is chosen.
4. **iOS `audio_service` + `youtube_explode_dart` Sideload Behavior:** Needs verification on a free-Apple-ID sideloaded iPhone that `just_audio` handles GVS `403`/throttling retries cleanly with `UIBackgroundModes: audio` enabled.

---

## Sources

- Google Developers – YouTube Platform Overview: https://developers.google.com/youtube
- YouTube Data API v3 Docs: https://developers.google.com/youtube/v3/docs
- YouTube Data API v3 – `playlists.list`: https://developers.google.com/youtube/v3/docs/playlists/list
- YouTube API Services Developer Policies: https://developers.google.com/youtube/terms/developer-policies
- YouTube Terms of Service: https://www.youtube.com/t/terms
- `ytmusicapi` GitHub & Docs: https://github.com/sigma67/ytmusicapi and https://ytmusicapi.readthedocs.io
- `ytmusicapi_dart` on pub.dev: https://pub.dev/packages/ytmusicapi_dart
- `dart_ytmusic_api` on pub.dev: https://pub.dev/packages/dart_ytmusic_api
- `youtube_explode_dart` on pub.dev & GitHub Issues: https://pub.dev/packages/youtube_explode_dart and https://github.com/Hexer10/youtube_explode_dart/issues
- `yt-dlp` GitHub (PO Token & SABR docs): https://github.com/yt-dlp/yt-dlp
- `Harmony-Music` GitHub Releases: https://github.com/anandnet/Harmony-Music/releases
- `OuterTune` & `SimpMusic` GitHub issues (PO-token / 1 MB cap discussions): https://github.com/maxrave-dev/SimpMusic/issues/1378
- Android `MediaSessionManager` & `NotificationListenerService`: https://android.googlesource.com/platform/frameworks/base/+/73e23e2/media/java/android/media/session/MediaSessionManager.java
- YouTube Music Android `MediaBrowserService` allowlist analysis: https://github.com/malashhab/F-Auto
- Apple Developer – `MPMusicPlayerController`: https://developer.apple.com/documentation/mediaplayer/mpmusicplayercontroller
- iOS `MediaRemote` entitlements & AMFI restrictions: https://vertexaisearch.cloud.google.com/grounding-api-redirect/AUZIYQEnySOgeq4QkN_z_BdSDoKOkGD_CyA1UuqUz1hCIGkJSGTgM9v4-On30QXLcUgwhpjXySmkU7qoADOvXuuNYqkEnxhuPD3Bj6OIIDwy2c6h-9m_UPkbcPPszt0OT0pSqmklXADMPN43KzP4yBGx2FI=
- iOS `youtubemusic://` URL scheme: https://gist.github.com/esprengle/d73c9e7a3757741a3860990fac8cd7d5

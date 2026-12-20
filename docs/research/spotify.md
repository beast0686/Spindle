> Research findings for [#2](https://github.com/beast0686/Spindle/issues/2). Throwaway branch, never merged. Written by a Gemini Hydrogen (medium) agent on 2026-12-21; verify before relying on it.

# Spotify Integration for a Sideloaded Flutter App (Spindle)

## Answer

- **Achievable Tier (iOS & Android): Full Tier (High confidence)** — Spindle can browse the user's library (playlists, saved albums, followed artists, saved tracks) in its own LCD menus **and** control playback, including playing Spindle's own custom-shuffled track lists.
- **Recommended Route (Hybrid Official Stack, No Backend):**
  1. **Auth:** OAuth 2.0 **Authorization Code Flow with PKCE** via [`flutter_appauth`](https://pub.dev/packages/flutter_appauth) (using only the user-registered `client_id`, no `client_secret` and no token-swap server). Do **not** rely on Implicit Grant (`response_type=token`), which Spotify permanently sunset on **November 27, 2025** ([Spotify Developer Blog / Docs](https://developer.spotify.com/blog/2025-10-14-reminder-oauth-migration-27-nov-2025)).
  2. **Library Browsing & Ordered Queue Playback:** **Spotify Web API** (via [`spotify`](https://pub.dev/packages/spotify) `^0.16.1` or direct HTTP requests with the PKCE token).
  3. **Local Device Wake, State Sync & Fallback Controls:** **Spotify App Remote SDK** via [`spotify_sdk`](https://pub.dev/packages/spotify_sdk) (`v4.0.0`), which requires the official Spotify app to be installed and logged in on the phone.
- **Remote-Only Fallback:** Using **App Remote SDK alone** (without Web API) only reaches the **Remote Tier** (plus minimal recommended content via `ContentApi`), because App Remote cannot browse the user's saved tracks, saved albums, followed artists, or full playlist catalog.
- **Developer-Mode Fit:** Because each user builds Spindle with their own Spotify Developer credentials, Spotify's **2026 Personal Tier** rules (5-user cap, Premium account required for the developer) fit Spindle's distribution model cleanly without needing Business Tier KYB verification.

---

## Findings

### 1. Developer Mode & Policy Rules (Late 2026)

Between February and late 2026, Spotify overhauled its developer platform, replacing *Development Mode* and *Extended Quota Mode* with a three-tier system: **Personal**, **Business**, and **Partner** ([Spotify for Developers](https://developer.spotify.com/blog/2026-12-08-updates-to-spotify-for-developers)).

- **Personal Tier (formerly Development Mode):**
  - **Spotify Premium Required:** Since February 2026, the account registering and operating a Personal-tier Client ID must maintain an active **Spotify Premium** subscription ([Spotify for Developers](https://developer.spotify.com/personal/documentation/web-api/concepts/access-tiers)).
  - **User Cap & Allowlisting:** Capped at **5 users** (the owner plus up to 5 users explicitly added via User Management in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard)), reduced from 25 in February 2026 ([Spotify for Developers](https://developer.spotify.com/personal/documentation/web-api/concepts/access-tiers)). Unlisted users receive `403 Forbidden`.
  - **Client IDs & Shared Quota:** Developers can create up to **25 Client IDs** per account (restored from 1 in July 2026), sharing an account-level quota pool; exceeding it returns `429 Too Many Requests` with `"reason": "QUOTA_EXCEEDED"` ([Spotify for Developers](https://developer.spotify.com/blog/2026-07-23-web-api-quota-updates); [Minitune](https://minitune.app/blog/spotify-api-lockdown)). Search queries in Personal/Dev mode are capped at 10 results per request ([Minitune](https://minitune.app/blog/spotify-api-lockdown)).
- **Business Tier (formerly Extended Quota Access):** Spotify removed the 250,000 MAU minimum in 2026, but now requires a legally registered business and **Know Your Business (KYB)** verification ([Spotify for Developers](https://developer.spotify.com/blog/2026-12-08-updates-to-spotify-for-developers)). This is not needed when each user registers their own Personal-tier Client ID.

### 2. Authentication (PKCE with No Backend)

- **No Backend Required:** Spotify's Authorization Code Flow with PKCE works directly from mobile apps using only `client_id`—no `client_secret` and no token-swap server are needed for either initial token exchange or token refresh (`POST https://accounts.spotify.com/api/token` with `grant_type=refresh_token` and `client_id`) ([Spotify for Developers](https://developer.spotify.com/personal/documentation/web-api/concepts/refresh-tokens)).
- **Implicit Grant Sunset (Critical):** Spotify ended support for Implicit Grant (`response_type=token`) and unencrypted HTTP redirect URIs on **November 27, 2025** ([Spotify for Developers](https://developer.spotify.com/blog/2025-10-14-reminder-oauth-migration-27-nov-2025)).
- **iOS SDK vs. Flutter Auth:** The native iOS SDK (`SPTSessionManager`) natively uses PKCE when `tokenSwapURL` and `tokenRefreshURL` are omitted from `SPTConfiguration` ([Spotify for Developers](http://community.spotify.com/forum/t5/Spotify-for-Developers/PKCE-support-and-example-code-for-iOS-SDK/td-p/5967097)). However, in Flutter, `spotify_sdk`'s `getAccessToken` on Android historically did not return a refresh token ([StackOverflow](https://stackoverflow.com/questions/69803097/flutter-spotify-sdk-refresh-access-token)). Using `flutter_appauth` for Web API PKCE (yielding both `access_token` and `refresh_token`) alongside `spotify_sdk` for App Remote control avoids hourly re-login prompts.
- **Sideloading Credentials:** Each builder registers their own redirect URI (custom URL scheme, e.g., `spindle://callback`), iOS Bundle ID (matching the sideloaded IPA's Bundle ID from Sideloadly/AltStore/Xcode), and Android package name + signing keystore SHA-1 fingerprint in the Spotify Developer Dashboard ([Spotify for Developers](https://developer.spotify.com/documentation/android/tutorials/authorization)).

### 3. Library Browsing (Web API vs. App Remote)

- **Web API Library Endpoints (Full Tier):**
  - **Playlists:** `GET /v1/me/playlists` (requires `playlist-read-private`, `playlist-read-collaborative`) and `GET /v1/playlists/{playlist_id}/items` (note: Spotify transitioned `/tracks` sub-endpoints toward `/items` with `items.item` response wrappers in 2026; December 2026 changelog clarified that user-accessible playlists are not restricted solely to owned/collaborative playlists, subject to visibility/scopes) ([Spotify Web API Reference](https://developer.spotify.com/personal/documentation/web-api/references/changes/february-2026); [Spotify Changelog](https://developer.spotify.com/personal/documentation/web-api/references/changes/december-2026)).
  - **Saved Tracks & Albums:** `GET /v1/me/tracks` and `GET /v1/me/albums` (`user-library-read`) ([Spotify Web API Reference](https://developer.spotify.com/business/documentation/web-api/reference)). *Note:* Library mutations/checks (`PUT`/`DELETE`/`GET .../contains`) consolidated under `/me/library` in 2026 ([Spotify Changelog](https://developer.spotify.com/personal/documentation/web-api/references/changes/february-2026)).
  - **Followed Artists:** `GET /v1/me/following?type=artist` (`user-follow-read`) ([Spotify Web API Reference](https://developer.spotify.com/personal/documentation/web-api/reference)).
  - **2026 Restrictions to Avoid:** Several catalog/bulk endpoints were removed or restricted in Personal/Dev mode in February 2026 (`GET /artists/{id}/top-tracks`, `GET /browse/new-releases`, `GET /artists`, `GET /albums`, `POST /users/{user_id}/playlists` replaced by `POST /me/playlists`), though some Personal-tier catalog reversions were posted in December 2026 ([Spotify Changelog](https://developer.spotify.com/personal/documentation/web-api/references/changes/february-2026); [Spotify Changelog](https://developer.spotify.com/personal/documentation/web-api/references/changes/december-2026)).
- **App Remote SDK `ContentApi`:** Only exposes `getRecommendedContentItems` and `getChildrenOfItem` (recommended/fitness/podcast/station containers), **not** the user's full library ([Spotify Android SDK Docs](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ContentApi.html)).

### 4. Playback, Custom Shuffled Queues, Seek, Volume, Metadata & Background Behaviour

| Capability | Web API (`PUT /v1/me/player/...`) | iOS App Remote SDK (`SPTAppRemote`) | Android App Remote SDK (`SpotifyAppRemote`) |
| :--- | :--- | :--- | :--- |
| **Account Requirement** | **Premium required** for all Player endpoints ([Web API Docs](https://developer.spotify.com/personal/documentation/web-api/reference/start-a-users-playback)). | Free or Premium (Free is shuffle-restricted; Premium is on-demand) ([iOS SDK Docs](https://developer.spotify.com/personal/documentation/ios/getting-started)). | Free or Premium (same Spotify app rules) ([Spotify Docs](https://developer.spotify.com/blog/2018-09-14-updates-mobile-platform)). |
| **Arbitrary Ordered Track List (Spindle Shuffle)** | **Yes:** `PUT /v1/me/player/play` accepts `"uris": [...]` in exact order ([Web API Docs](https://developer.spotify.com/personal/documentation/web-api/reference/start-a-users-playback)). No hard cap documented, but large arrays hit `413 Payload Too Large` ([GitHub Issue](https://github.com/spotify/web-api/issues/1483)), so long lists should be chunked/queued via `POST /v1/me/player/queue`. | **Single URI only** (`play(uri)` + `enqueueTrackUri(uri)` one by one over IPC) ([iOS SDK Reference](https://spotify.github.io/ios-sdk/html/Protocols/SPTAppRemotePlayerAPI.html)). | **Single URI only** (`PlayerApi.play(uri)` + `queue(uri)` one by one over IPC) ([Android SDK Docs](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/PlayerApi.html)). |
| **Seek** | `PUT /v1/me/player/seek?position_ms=...` ([Web API Docs](https://developer.spotify.com/personal/documentation/web-api/reference)). | `seekToPosition(_:callback:)` in ms ([iOS SDK Reference](https://spotify.github.io/ios-sdk/html/Protocols/SPTAppRemotePlayerAPI.html)). | `PlayerApi.seekTo(long positionMs)` ([Android SDK Docs](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/PlayerApi.html)). |
| **Volume** | `PUT /v1/me/player/volume?volume_percent=...` ([Web API Docs](https://developer.spotify.com/personal/documentation/web-api/reference)). | **Not supported** in `SPTAppRemotePlayerAPI` (uses iOS system volume). | `ConnectApi.getVolumeState()` ([Android SDK Docs](https://github.com/spotify/android-sdk/blob/master/app-remote-lib/CHANGELOG.md)). |
| **Now-Playing Metadata & Artwork** | `GET /v1/me/player` + image URLs in track/album objects. | Real-time `playerState` subscription + `getImage` (`SpotifySdk.getImage`) ([pub.dev](https://pub.dev/packages/spotify_sdk)). | Real-time `PlayerState` subscription + `ImagesApi` (`SpotifySdk.getImage`) ([pub.dev](https://pub.dev/packages/spotify_sdk)). |

- **Background & Wake Behaviour:**
  - **Web API `404 NO_ACTIVE_DEVICE`:** When the Spotify mobile app is closed or backgrounded/screen-locked (~10 minutes), OS power management suspends its Spotify Connect socket, causing `GET /v1/me/player/devices` to omit the phone and `PUT /v1/me/player/play` to fail with `404 NO_ACTIVE_DEVICE` ([Spotify Community / Docs](https://community.spotify.com/forum/en/discussion/7559039/android-playback-disappears-from-web-api-after-10-min-in-background-while-music-continues)).
  - **iOS App Remote:** Cannot be tested on the iOS Simulator (requires physical device with Spotify installed) ([Spotify iOS SDK Docs](https://developer.spotify.com/personal/documentation/ios/getting-started)). Requires `LSApplicationQueriesSchemes` (`spotify`) in `Info.plist` ([Spotify iOS SDK Docs](https://developer.spotify.com/personal/documentation/ios/getting-started)). Waking a dormant Spotify app triggers a **visible app-switch** to Spotify and back via redirect URI; Spotify recommends disconnecting on `applicationWillResignActive` and reconnecting on `applicationDidBecomeActive` ([Spotify iOS SDK Docs](https://developer.spotify.com/documentation/ios/concepts/application-lifecycle)).
  - **Android App Remote:** On **Android 14+ (API 34+)**, calling `SpotifyAppRemote.connect()` from a background service without a foreground UI is blocked (`Background activity launch blocked!`) ([`spotify/android-sdk` Issue #361](https://github.com/spotify/android-sdk/issues/361)). Connection must be initiated while Spindle is in the foreground (and can then be held by a Foreground Service).
  - **30-Second Idle Timeout:** App Remote connections drop if playback remains paused/idle for ~30 seconds ([Spotify Docs / Issues](https://community.spotify.com/forum/en/discussion/7077461/ios-android-remote-sdk-loses-connection-after-paused-for-30s-or-more)).

### 5. Flutter Plugin Ecosystem & Maintenance State

- **[`spotify_sdk`](https://pub.dev/packages/spotify_sdk) (`v4.0.0`, late 2026):** Actively maintained in a federated monorepo (`spotify_sdk_android`, `spotify_sdk_ios`, `spotify_sdk_web`, `spotify_sdk_platform_interface`) ([GitHub](https://github.com/brim-borium/spotify_sdk/blob/master/CHANGELOG.md); [pub.dev](https://pub.dev/packages/spotify_sdk)). Auto-downloads the Android App Remote `.aar` during Gradle build, updates Android Auth to `5.0.0` (`RedirectUriReceiverActivity`), and adds typed `SpotifyException` errors ([pub.dev](https://pub.dev/packages/spotify_sdk/changelog)). Covers App Remote only, not Web API library endpoints.
- **[`spotify`](https://pub.dev/packages/spotify) (`v0.16.1`):** Dart 3 / null-safe Web API client covering library, search, and player endpoints ([pub.dev](https://pub.dev/packages/spotify/example)).
- **[`flutter_appauth`](https://pub.dev/packages/flutter_appauth):** Recommended for OAuth 2.0 + PKCE to obtain both `access_token` and `refresh_token` without a backend ([pub.dev](https://pub.dev/packages/flutter_appauth)).

---

## Options and Trade-offs

| Option | Achievable Tier | Backend Needed? | Custom Shuffled Queue | ToS & Breakage Risk |
| :--- | :--- | :--- | :--- | :--- |
| **1. Hybrid Official (Recommended):** `flutter_appauth` (PKCE) + Web API + `spotify_sdk` (App Remote) | **Full** (iOS & Android) | No | Yes (`PUT /me/player/play` `uris` + `POST /me/player/queue`) | **Low ToS risk.** Subject to 2026 Personal-tier 5-user cap & Premium requirement; requires Spotify app installed. |
| **2. App Remote Only:** `spotify_sdk` only | **Remote** (iOS & Android) | No | Poor (single-URI `play` + sequential `enqueue` over IPC) | **Low ToS risk.** Cannot browse user's library; drops on 30s idle pause. |
| **3. Unofficial Embedded Receiver:** `librespot` / `go-librespot` via FFI | **Full** (in theory) | No | Full native audio queue | **High ToS & breakage risk.** Violates Spotify ToS/DRM. In 2025–2026, Mercury/Keymaster `403` errors, `login5` rejecting developer Client IDs, and missing audio keys (`0 1`) on newer accounts frequently break playback ([librespot GitHub](https://github.com/librespot-org/librespot/issues/1649?timeline_page=2); [GitHub](https://gist.github.com/stiefenm/1f8c1231462ec6c41e29832e758f338d)). |

---

## Risks and Unknowns

1. **Exact `uris` Array Limit on `PUT /v1/me/player/play`:** Spotify does not publish a hard numerical limit (only HTTP `413 Payload Too Large` on oversized bodies). A hands-on prototype should verify a safe chunk size (e.g., 50–100 URIs) and feed remaining tracks via `POST /v1/me/player/queue`.
2. **Cold-Start Wake Flow UX (iOS & Android):** If the Spotify app is force-closed or suspended, Web API `play` will return `404 NO_ACTIVE_DEVICE`. Prototype on physical iPhone and Android 14+ devices to verify how smoothly `spotify_sdk.connectToSpotifyRemote` wakes Spotify (app-switch on iOS; foreground-only connect on Android 14+) before issuing Web API `play`.
3. **`spotify` (`0.16.1`) Dart Package 2026 Schema Compatibility:** Verify whether `spotify: ^0.16.1` has updated its playlist item deserialization for Spotify's 2026 `/playlists/{id}/items` (`items.item`) schema changes, or whether Spindle should call those endpoints directly via `dio`/`http`.
4. **Sideloaded Signing & Redirect URI Hygiene:** Each builder must ensure their Android release keystore SHA-1 and iOS sideloaded Bundle ID match their Spotify Developer Dashboard settings, otherwise `AUTHENTICATION_SERVICE_UNAVAILABLE` / redirect failures occur.

---

## Sources

- Spotify Developer Dashboard: https://developer.spotify.com/dashboard
- Spotify for Developers — Personal / Business / Partner Tiers & User Caps (2026): https://developer.spotify.com/blog/2026-12-08-updates-to-spotify-for-developers and https://developer.spotify.com/personal/documentation/web-api/concepts/access-tiers
- Spotify Web API Changelogs (Feb, Mar, Dec 2026): https://developer.spotify.com/personal/documentation/web-api/references/changes/february-2026, https://developer.spotify.com/personal/documentation/web-api/references/changes/february-2026, https://developer.spotify.com/personal/documentation/web-api/references/changes/december-2026, https://developer.spotify.com/personal/documentation/web-api/references/changes/december-2026
- Spotify Implicit Grant Deprecation (Nov 27, 2025) & PKCE Refresh Flow: https://developer.spotify.com/blog/2025-10-14-reminder-oauth-migration-27-nov-2025 and https://developer.spotify.com/personal/documentation/web-api/concepts/refresh-tokens
- Spotify Web API Player & Library Reference: https://developer.spotify.com/personal/documentation/web-api/reference and https://developer.spotify.com/personal/documentation/web-api/references/changes/february-2026
- Spotify iOS SDK Docs & Reference: http://community.spotify.com/forum/t5/Spotify-for-Developers/PKCE-support-and-example-code-for-iOS-SDK/td-p/5967097, https://developer.spotify.com/documentation/ios/concepts/application-lifecycle, https://spotify.github.io/ios-sdk/html/Protocols/SPTAppRemotePlayerAPI.html
- Spotify Android SDK (`spotify/android-sdk`) & Android 14 Background Issue: https://github.com/spotify/android-sdk and https://github.com/spotify/android-sdk/issues/361
- Flutter Packages: https://pub.dev/packages/spotify_sdk, `spotify` (`0.16.1`) on pub.dev (https://pub.dev/packages/spotify/example), `flutter_appauth` on pub.dev (https://pub.dev/packages/flutter_appauth)
- `librespot` 2025–2026 Auth/Key Issues: https://github.com/librespot-org/librespot/issues/1649?timeline_page=2 and https://gist.github.com/stiefenm/1f8c1231462ec6c41e29832e758f338d

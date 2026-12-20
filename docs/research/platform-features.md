> Research findings for [#6](https://github.com/beast0686/Spindle/issues/6). Throwaway branch, never merged. Written by a Gemini Hydrogen (medium) agent on 2026-12-21; verify before relying on it.

# Platform Features in Flutter: iOS & Android Parity for Spindle

## Answer

- **Full Tier (Spindle owns playback) — High confidence (both platforms):** `audio_service` + `audio_session` provides near-complete parity with the Swift app for background audio, lock-screen/Control Center/notification metadata, and AirPods/headset controls on both iOS (`MPNowPlayingInfoCenter` / `MPRemoteCommandCenter`) and Android (`MediaSessionCompat` + `mediaPlayback` foreground service).
- **Remote Tier ("control any playing app") — High confidence (asymmetric across platforms):**
  - **Android:** Achievable for any playing Service app (Spotify, YouTube Music, Apple Music) via a small Kotlin `MethodChannel`/`EventChannel` using `MediaSessionManager.getActiveSessions()` + `NotificationListenerService`. Requires user onboarding for Android 13–15+ **Restricted Settings** on sideloaded APKs.
  - **iOS:** **Impossible** for arbitrary third-party apps on non-jailbroken devices (including sideloaded IPAs). `MediaRemote.framework` requires Apple-internal entitlements rejected by AMFI, and `audio_service` cannot control another app's session. Only Apple Music (`Music.app`) can be controlled via `MPMusicPlayerController.systemMusicPlayer`.
- **Wheel volume without HUD, haptics, click sounds, battery, Guided Access/Screen Pinning, and custom fonts — High confidence:** All are achievable on both platforms via pub.dev packages (`flutter_volume_controller`, `haptic_feedback`, `flutter_soloud`/`audioplayers`, `battery_plus`, `kiosk_mode`) and `pubspec.yaml` fonts, with minor platform-specific behavioral differences (e.g., iOS 5% battery steps, iOS `MPVolumeView` visibility rules, Android discrete volume steps).

---

## Findings

### 1. Background Audio, Lock Screen, Control Center / Notifications & Headset Controls

#### When Spindle Owns Playback (Full Tier / On-Device Files)
- **Flutter route (`audio_service` + `audio_session`):** `audio_service` wraps your audio player inside an `AudioHandler` and bridges `MediaItem` and `PlaybackState` to native system media controls on both iOS and Android ([pub.dev/packages/audio_service](https://pub.dev/packages/audio_service)).
- **iOS:** `audio_service` maps `AudioHandler` state directly to `MPNowPlayingInfoCenter` (lock screen & Control Center metadata/artwork) and `MPRemoteCommandCenter` (play, pause, skip, seek, headset/AirPods clicks, CarPlay) ([pub.dev/packages/audio_service](https://pub.dev/packages/audio_service)). Requires `UIBackgroundModes` containing `audio` in `Info.plist` and an active `AVAudioSession` configured via `audio_session` (`AudioSessionConfiguration.music()`) ([pub.dev/packages/audio_service](https://pub.dev/packages/audio_service)). iOS may hide or disable `MPRemoteCommandCenter` buttons if actions are not declared in `PlaybackState.controls` / `systemActions`, or if no audio session is active ([pub.dev/packages/audio_service](https://pub.dev/packages/audio_service)).
- **Android:** `audio_service` runs `com.ryanheise.audioservice.AudioService` with a `MediaButtonReceiver` to drive media notifications, lock screen controls, headset clicks, and Android Auto ([pub.dev/packages/audio_service](https://pub.dev/packages/audio_service)). For Android 14+ (API 34+), `AndroidManifest.xml` must declare `WAKE_LOCK`, `FOREGROUND_SERVICE`, and `FOREGROUND_SERVICE_MEDIA_PLAYBACK` permissions and set `android:foregroundServiceType="mediaPlayback"` on the service; starting the service outside a user-initiated context throws `ForegroundServiceStartNotAllowedException` ([developer.android.com](https://developer.android.com), [pub.dev/packages/audio_service](https://pub.dev/packages/audio_service)).

#### When Another App Owns Playback (Remote Tier)
- **iOS:** `audio_service` **cannot** be used in Remote Tier. Activating Spindle's `AVAudioSession` / `MPNowPlayingInfoCenter` interrupts and pauses the other app's playback, and iOS provides no public API to proxy Control Center or AirPods events for another app.
- **Android:** `audio_service` is not used in Remote Tier; instead, Spindle queries `MediaSessionManager` (see Section 7). Hardware headset/AirPods media buttons continue routing directly to whichever app holds the active `MediaSession` (the Service's own app).

---

### 2. System Volume from the Click Wheel Without the System HUD

- **Flutter route (`flutter_volume_controller` or `volume_controller`):** Both packages expose `showSystemUI = false` (or `updateShowSystemUI(false)`) on iOS and Android ([pub.dev/packages/flutter_volume_controller](https://pub.dev/packages/flutter_volume_controller), [pub.dev/packages/volume_controller](https://pub.dev/packages/volume_controller)).
- **iOS:** Under the hood, plugins use a hidden `MPVolumeView` slider ([pub.dev/packages/flutter_volume_controller](https://pub.dev/packages/flutter_volume_controller)).
  - **iOS 16–18+ caveat:** Setting `isHidden = true` or `alpha = 0.0` causes UIKit/MediaPlayer to disable HUD suppression on iOS 16–18+ ([developer.apple.com](https://developer.apple.com)). The `MPVolumeView` must remain attached to an active window hierarchy with `isHidden = false`, a non-zero tiny `alpha` (e.g., `0.001` or `0.0001`), and a `1x1` or `CGRect.zero` frame.
  - **Simulator & mute limitations:** `MPVolumeView` does not work on the iOS Simulator and requires a physical device ([pub.dev/packages/flutter_volume_controller](https://pub.dev/packages/flutter_volume_controller), [developer.apple.com](https://developer.apple.com)). iOS also lacks a public media mute API, so mute is simulated by setting volume to `0.0` ([pub.dev/packages/volume_controller](https://pub.dev/packages/volume_controller)).
- **Android:** Setting `showSystemUI = false` omits `AudioManager.FLAG_SHOW_UI` when changing `STREAM_MUSIC` programmatically, suppressing the OSD. However, pressing physical hardware volume buttons still triggers the system volume slider unless intercepted natively ([pub.dev/packages/flutter_volume_controller](https://pub.dev/packages/flutter_volume_controller)). Volume is stepped in integer indices (typically 0–15, varying by OEM) rather than iOS's continuous `0.0–1.0` float (*inferred from Android `AudioManager` stream model*).

---

### 3. Haptic Ticks and Click Sounds with Low Latency

- **Haptics:**
  - Flutter's built-in `HapticFeedback.selectionClick()` (`package:flutter/services.dart`) calls `UISelectionFeedbackGenerator().selectionChanged()` on iOS and `View.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)` on Android ([flutter.dev](https://flutter.dev)).
  - **Latency nuance:** Flutter's iOS engine allocates a fresh `UISelectionFeedbackGenerator` per call without `prepare()`, which can add cold-start latency on rapid wheel ticks. Packages such as `haptic_feedback` / `haptic_kit` expose `prepare()` to pre-warm the Taptic Engine on gesture start ([pub.dev/packages/haptic_feedback](https://pub.dev/packages/haptic_feedback)).
- **Click Sounds:**
  - **iOS system click (`1104`):** `AudioServicesPlaySystemSound(1104)` plays the built-in keyboard "Tock" sound, respects the physical Ring/Silent switch, and does not trigger `AVAudioSession` ducking of background music ([developer.apple.com](https://developer.apple.com)). Flutter has no built-in Dart API for `AudioServicesPlaySystemSound`, so using `1104` requires a small Swift `MethodChannel`.
  - **Cross-platform pre-loaded SFX:** `flutter_soloud` (C++ SoLoud + miniaudio engine) provides ultra-low-latency, sample-accurate playback from memory across iOS and Android ([pub.dev/packages/flutter_soloud](https://pub.dev/packages/flutter_soloud)). Lighter alternatives are `soundpool` (pre-decodes short clips in memory; Android `SoundPool` truncates clips >1 MB) ([pub.dev/packages/soundpool](https://pub.dev/packages/soundpool), [developer.android.com](https://developer.android.com)) and `audioplayers`'s `AudioPool` ([pub.dev/packages/audioplayers](https://pub.dev/packages/audioplayers)).
  - **Mixing & silent-switch trade-off:** On Android, configuring `SoundPool` with `AudioAttributes.USAGE_ASSISTANCE_SONIFICATION` and `CONTENT_TYPE_SONIFICATION` overlays clicks onto background music without requesting audio focus ([developer.android.com](https://developer.android.com)). On iOS, playing bundled audio via `AVAudioPlayer`/`flutter_soloud` under `.playback` ignores the hardware Ring/Silent switch (unlike `AudioServicesPlaySystemSound`), though `.mixWithOthers` prevents pausing background music ([developer.apple.com](https://developer.apple.com)).

---

### 4. Battery Level, Charging, and Low-Power State

- **Flutter route (`battery_plus`):** Supports both iOS and Android for:
  - `batteryLevel` (`Future<int>`, 0–100) ([pub.dev/packages/battery_plus](https://pub.dev/packages/battery_plus)).
  - `onBatteryStateChanged` (`Stream<BatteryState>`: charging, discharging, full, etc.) ([pub.dev/packages/battery_plus](https://pub.dev/packages/battery_plus)).
  - `isInBatterySaveMode` (`Future<bool>`): maps to Low Power Mode on iOS and Power Save Mode on Android ([pub.dev/packages/battery_plus](https://pub.dev/packages/battery_plus)).
- **Gaps & platform differences:**
  - `battery_plus` does **not** provide a stream for `batteryLevel` or `isInBatterySaveMode` changes; apps must poll periodically or re-query on `onBatteryStateChanged` ([pub.dev/packages/battery_plus](https://pub.dev/packages/battery_plus)). (If instant low-power badge updates are desired, a small `EventChannel` observing `NSProcessInfoPowerStateDidChange` on iOS and `ACTION_POWER_SAVE_MODE_CHANGED` on Android can supplement `battery_plus`.)
  - On iOS, `UIDevice.current.batteryLevel` is reported in **5% (`0.05`) increments** on physical devices and returns `-1.0` on the Simulator ([developer.apple.com](https://developer.apple.com), [pub.dev/packages/battery_plus](https://pub.dev/packages/battery_plus)).

---

### 5. Detecting Guided Access (iOS) and Screen Pinning / Lock Task (Android)

- **Flutter route (`kiosk_mode`):** Supports both platforms ([pub.dev/packages/kiosk_mode](https://pub.dev/packages/kiosk_mode)):
  - **iOS:** `getKioskMode()` checks `UIAccessibility.isGuidedAccessEnabled`, and `watchKioskMode()` streams real-time changes via `UIAccessibility.guidedAccessStatusDidChangeNotification` ([developer.apple.com](https://developer.apple.com), [pub.dev/packages/kiosk_mode](https://pub.dev/packages/kiosk_mode)). Consumer/sideloaded apps cannot programmatically start Guided Access (`startKioskMode()` cannot bypass Apple's restriction without MDM); the user must enable it manually (e.g., triple-clicking the side button) ([pub.dev/packages/kiosk_mode](https://pub.dev/packages/kiosk_mode)).
  - **Android:** `getKioskMode()` queries `ActivityManager.getLockTaskModeState()` (API 23+, replacing deprecated `isInLockTaskMode()`), which distinguishes `LOCK_TASK_MODE_NONE` (`0`), `LOCK_TASK_MODE_LOCKED` (`1`, enterprise Device Owner), and `LOCK_TASK_MODE_PINNED` (`2`, user or app-initiated Screen Pinning) ([developer.android.com](https://developer.android.com), [pub.dev/packages/kiosk_mode](https://pub.dev/packages/kiosk_mode)). Because Android has no system broadcast for pinning changes, `watchKioskMode()` polls periodically ([pub.dev/packages/kiosk_mode](https://pub.dev/packages/kiosk_mode)). Unlike iOS, Android apps can programmatically prompt Screen Pinning via `startKioskMode()` (`startLockTask()`) ([pub.dev/packages/kiosk_mode](https://pub.dev/packages/kiosk_mode)).

---

### 6. Custom Fonts

- **100% cross-platform parity:** Declaring `.ttf`, `.otf`, or `.ttc` files under `flutter: fonts:` in `pubspec.yaml` bundles the fonts directly into both the iOS Runner bundle and the Android APK with no native Xcode or Gradle configuration ([docs.flutter.dev](https://docs.flutter.dev)).
- **Caveat:** If the Swift app relies on Apple system fonts (e.g., SF Pro), Android does not include them; bundle an explicit font family (and use `FontFeature.tabularFigures()` for track timers/counters) so LCD menus render identically on both OSes.

---

### 7. Android "Control Any Playing App" and iOS Counterpart

- **Android (`MediaSessionManager` + `NotificationListenerService`):**
  - Non-system apps can call `MediaSessionManager.getActiveSessions(ComponentName)` without the privileged `MEDIA_CONTENT_CONTROL` permission by declaring a `NotificationListenerService` protected by `android.permission.BIND_NOTIFICATION_LISTENER_SERVICE` in `AndroidManifest.xml` and having the user grant **Notification Access** in Settings ([developer.android.com](https://developer.android.com)).
  - Once bound (`onListenerConnected()`), `getActiveSessions()` returns `MediaController` instances for all active media apps, allowing Spindle to read metadata/playback state and send transport controls (`play`, `pause`, `skipNext`, `skipPrevious`, `seekTo`).
  - **Sideloading friction (Android 13–15+):** Android 13+ applies **Restricted Settings** to sideloaded APKs, blocking the Notification Access toggle with *"Restricted setting — For your security, this setting is currently unavailable"* ([developer.android.com](https://developer.android.com)). Users must attempt to toggle Notification Access once, then open *Settings > Apps > Spindle > 3-dot menu > Allow restricted settings*, authenticate, and return to enable Notification Access.
- **iOS Counterpart (Impossible on non-jailbroken devices):**
  - There is **no public iOS API** to inspect or control arbitrary third-party apps' media playback.
  - Apple's private `MediaRemote.framework` (`MRMediaRemote`) communicates with `mediaremoted`, which enforces Apple-internal entitlements (`com.apple.mediaremote.send-commands`, `com.apple.mediaremote.remote-control-discovery`, etc.). Standard free or paid Apple Developer provisioning profiles cannot sign binaries with private entitlements; AMFI rejects them at launch/install.
  - The only public iOS counterpart is `MPMusicPlayerController.systemMusicPlayer` (via a Swift `MethodChannel`), which controls **only** Apple's Music app (`Music.app`) and cannot control Spotify or YouTube Music.

---

## Options and Trade-offs

| Feature | Recommended Route | Alternative | Trade-off |
| :--- | :--- | :--- | :--- |
| **Background Audio (Full Tier)** | `audio_service` + `audio_session` | `just_audio_background` | `audio_service` supports multiple audio backends/Services; `just_audio_background` is simpler but locked to `just_audio`. |
| **Wheel Volume (No HUD)** | `flutter_volume_controller` | Custom `MethodChannel` + `MPVolumeView` / `AudioManager` | Plugin avoids boilerplate; custom channel gives direct control over iOS `MPVolumeView` `alpha`/`frame` tweaks if an iOS update breaks the plugin. |
| **Haptics & Click Sounds** | `haptic_feedback` (with `prepare()`) + platform-split sound (`1104` via Swift channel on iOS; `SoundPool` `USAGE_ASSISTANCE_SONIFICATION` on Android) | `HapticFeedback.selectionClick()` + `flutter_soloud` | Platform-split preserves iOS silent-switch behavior and zero audio-focus conflict; `flutter_soloud` is unified Dart/C++ with custom WAV support but ignores iOS silent switch under `.playback`. |
| **Guided Access / Pinning** | `kiosk_mode` | Custom `MethodChannel` | `kiosk_mode` already wraps `UIAccessibility.isGuidedAccessEnabled` and `getLockTaskModeState()` + polling. |
| **Control Any App (Remote Tier)** | Kotlin `NotificationListenerService` + `MediaSessionManager` on Android; `MPMusicPlayerController.systemMusicPlayer` (Apple Music only) on iOS | None on non-jailbroken iOS | Android achieves true "control any app" (with Restricted Settings onboarding); iOS is hard-limited by Apple's sandbox/entitlements. |

---

## Risks and Unknowns

1. **iOS `MPVolumeView` HUD suppression in future iOS releases:** Apple periodically tightens UIKit visibility checks (`alpha`, frame size, window attachment). Must be verified hands-on on a physical iPhone running the target iOS version (does not work on Simulator).
2. **Android 14–16+ `NotificationListenerService` & OEM battery killers:** Aside from Android 13+ Restricted Settings on sideloaded APKs, some OEMs aggressively kill background listener services or restrict `MediaSessionManager` updates when the screen is off. Needs hands-on testing on the target Android device.
3. **Wheel haptic + click latency under rapid rotation:** `flutter_soloud` vs `SoundPool` vs iOS `1104` during fast circular wheel gestures (60–120 ticks/sec) should be benchmarked on physical hardware to confirm no audio-session ducking or frame drops.
4. **Sideloading `UIBackgroundModes` & `audio_service` with free Apple ID:** Free Apple ID provisioning profiles support `UIBackgroundModes` (`audio`), but 7-day re-signing and bundle ID limits apply; not a technical blocker for `audio_service`, though CarPlay entitlements are unavailable without Apple approval.

---

## Sources

- `audio_service` package: https://pub.dev/packages/audio_service
- `audio_session` package: https://pub.dev/packages/audio_session
- `flutter_volume_controller` package: https://pub.dev/packages/flutter_volume_controller
- `volume_controller` package: https://pub.dev/packages/volume_controller
- `haptic_feedback` package: https://pub.dev/packages/haptic_feedback
- `flutter_soloud` package: https://pub.dev/packages/flutter_soloud
- `soundpool` package: https://pub.dev/packages/soundpool
- `audioplayers` package: https://pub.dev/packages/audioplayers
- `battery_plus` package: https://pub.dev/packages/battery_plus
- `kiosk_mode` package: https://pub.dev/packages/kiosk_mode
- Flutter Custom Fonts documentation: https://docs.flutter.dev
- Flutter `HapticFeedback` API & engine implementation: https://flutter.dev
- Apple Developer Documentation (`UIAccessibility.isGuidedAccessEnabled`, `UIDevice.batteryLevel`, `MPVolumeView`, `AVAudioSession`, `AudioServicesPlaySystemSound`): https://developer.apple.com
- Android Developers Documentation (`MediaSessionManager`, `NotificationListenerService`, `ActivityManager.getLockTaskModeState`, `SoundPool` / `AudioAttributes`, Android 14 Foreground Service types, Android 13+ Restricted Settings): https://developer.android.com

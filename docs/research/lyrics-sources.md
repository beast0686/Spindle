> Research findings for [#7](https://github.com/beast0686/Spindle/issues/7). Throwaway branch, never merged. Written by a Gemini Hydrogen (medium) agent on 2026-12-21; verify before relying on it.

# Synced-Lyrics Sources for a Sideload-Only, Backend-Free App

## Answer

* **No legal, backend-free, zero-auth source beats LRCLIB overall.** For a sideload-only Flutter app with no Spindle backend and per-user builds, **LRCLIB** remains the best primary synced-lyrics source (**High confidence**, based on [lrclib.net](https://lrclib.net/docs) and open-source client adoption). Its public catalog exceeds **22 million** synced and unsynced tracks, requires no API key or user account, matches directly by title, artist, album, and duration (`±2 s`), and can be queried directly from the phone over HTTPS.
* **Commercial licensed APIs (Musixmatch, LyricFind) cannot replace LRCLIB in this architecture.** Musixmatch’s free tier truncates lyrics to **30%** and withholds synced/rich-sync data, while full access requires a commercial contract (`sales@musixmatch.com`) and restricts caching/redistribution ([Musixmatch Developer Portal](https://developer.musixmatch.com/)). LyricFind has no free or self-serve developer tier ([lyricfind.com](https://www.lyricfind.com/)).
* **Service-native unofficial endpoints (Spotify, Apple Music, YouTube Music) and unofficial Musixmatch have broader mainstream or syllable-level coverage, but all carry high breakage and ToS risk.** Musixmatch retired its unofficial desktop endpoint (`apic-desktop.musixmatch.com`) in 2025–2026 (returning 56-zero dummy tokens and decoy payloads), and Spotify broke `open.spotify.com/get_access_token` in March 2025 by adding a TOTP challenge (**High confidence**, observed in `moehmeni/syncedlyrics` and `librespot` issue tracking).
* **Recommended route:** Keep **LRCLIB** as the default primary provider for all four Services, optionally adding **NetEase Cloud Music** (for CJK/Asian catalog and word-level YRC fallback) and **Megalobiz** (small secondary LRC fallback) as client-side fallbacks, plus optional user-supplied/active-Service unofficial extractors (e.g., Apple Music `amp-api` TTML or YouTube Music InnerTube) only if the user explicitly opts in (**Medium confidence**—client-side reliability of NetEase/QQ outside China and unofficial Musixmatch mobile endpoints requires hands-on testing).

---

## Findings

### 1. LRCLIB (Current Baseline)
* **Coverage & regional strength:** Over **22 million** synced and unsynced tracks in the public community-driven database, with strong Western and general global coverage (reported in `lrclib.net` / `tranxuanthang/lrclib` documentation).
* **Sync quality:** Returns `syncedLyrics` (line-synced `.lrc`) and `plainLyrics` from `GET https://lrclib.net/api/get` ([lrclib.net](https://lrclib.net/docs)). Newer versions of LRCLIB and its companion `lyricsfile` YAML format also introduce word-level sync metadata (`hasWordSync`), though legacy `/api/get` consumers receive standard line-synced LRC ([lrclib.net](https://lrclib.net/docs), `tranxuanthang/lrclib`).
* **Matching & auth:** No API key or account required. Matches via `track_name`, `artist_name`, `album_name`, and `duration` (seconds, enforcing a **±2 seconds** window on `/api/get`, returning `404` if omitted or out of range) ([lrclib.net](https://lrclib.net/docs)). Requires a descriptive `User-Agent` header.
* **Rate limits & direct phone query:** IP-based limits of roughly **45 req/min** (generic/anonymous) and **90 req/min** (identified `User-Agent`), returning HTTP `429` with `Retry-After` ([lrclib.net](https://lrclib.net/docs)). Queries run directly from the phone with no backend.
* **ToS / licensing:** The LRCLIB server is MIT-licensed open-source software; LRCLIB does not impose commercial API paywalls, though underlying user-submitted lyrics remain subject to original copyright holders' rights (`tranxuanthang/lrclib`).

### 2. Musixmatch (Official API & Unofficial Endpoints)
* **Coverage & sync quality:** Over **14 million** lyrics in 50+ languages, powering Spotify, Apple Music, and Instagram (`developer.musixmatch.com`). Supports line-synced (`track.subtitle.get`) and character/word-level rich sync (`track.richsync.get`).
* **Official API tiers, cost, and ToS:**
  * **Free / Evaluation tier ($0):** Capped at ~2,000 calls/day, returns only **30% of lyrics text**, and withholds full synced and rich-sync payloads ([Musixmatch Developer Portal](https://developer.musixmatch.com/)).
  * **Commercial tier:** Custom enterprise pricing via `sales@musixmatch.com` / `apisupport@musixmatch.com`. Standard self-serve terms are strictly **non-commercial**, and long-term local caching or database redistribution is prohibited without a commercial license ([Musixmatch Developer Portal](https://developer.musixmatch.com/)). Not viable for an open-source, per-user-build sideloaded app.
* **Unofficial endpoints (2025–2026 status):**
  * `apic-desktop.musixmatch.com` (`web-desktop-app-v1.0`) was **retired** by Musixmatch in 2025–2026: `token.get` now returns a 56-zero dummy token (`0000...`), and `macro.subtitles.get` returns HTTP 200 with poisoned decoy payloads (such as a hardcoded *"NOKIA"* track).
  * Open-source tools (`moehmeni/syncedlyrics`, Spicetify plugins, `spotDL`) have shifted to mobile app endpoints (`apic.musixmatch.com` with `app_id=android-player-v1.0`) or HMAC-signed web cookies, which can be called directly from a phone without a backend—but `moehmeni/syncedlyrics` issues (`#42`, `#55`, `#59`) document frequent `401` and upstream breakage.

### 3. NetEase Cloud Music & QQ Music
* **Coverage & regional strength:** Unmatched for **Mandopop, Cantopop, J-Pop, and K-Pop**, with reasonable mainstream Western pop coverage, but weaker than LRCLIB for Western indie/niche tracks (inferred from catalog focus and open-source provider lists such as `LiriQo` and `syncedlyrics`).
* **Sync quality:** Both provide **word-by-word / syllable-level** karaoke timing—**YRC** on NetEase and **QRC** on QQ Music—alongside standard line-synced LRC (`music.163.com`, `LiriQo`, `lyrimuse`, `klyrics`).
* **Auth, encryption & direct phone query:**
  * **NetEase:** `https://music.163.com/api/song/lyric?id={song_id}&lv=-1&kv=-1&tv=-1` can be queried directly from the phone without an API key, though internal POST endpoints use `weapi`/`eapi` AES/RSA encryption, and non-China IPs can encounter geo-blocks (some tools inject `X-Real-IP` headers, which is fragile).
  * **QQ Music:** Enforces strict **mainland China IP validation** (frequently failing outside China without a mainland proxy), and **QRC** payloads are compressed and **Triple-DES (DES)** encrypted, requiring reverse-engineered static client keys to decrypt on-device.

### 4. Apple Music (Official MusicKit vs. Unofficial Web API)
* **Official MusicKit / Apple Music API:** Does **not** expose lyrics text or timestamps (`Song` only includes a `hasLyrics` boolean; Apple Feedback requests such as `FB25664234` remain unfulfilled, per `developer.apple.com` forums). Furthermore, MusicKit entitlements require a paid Apple Developer Program account ($99/yr), unavailable to free-Apple-ID sideloads.
* **Unofficial Web API (`amp-api.music.apple.com`):**
  * Endpoint: `GET /v1/catalog/{storefront}/songs/{songID}/lyrics` (or `/syllable-lyrics`).
  * **Sync quality:** Delivers **TTML** XML with **word- and syllable-level** `begin`/`end` timestamps.
  * **Auth & direct phone query:** Requires both an Apple Music web-player Bearer JWT (extracted from `music.apple.com` JS bundles, rotates periodically) and the user's `media-user-token` cookie (requiring an active Apple Music subscription). Direct phone queries are possible without a backend only if the app extracts/refreshes the web JWT and the user supplies their Apple Music session cookie. Violates Apple ToS.

### 5. Spotify (Official Web API vs. Unofficial Color Lyrics)
* **Official Spotify Web API:** Does **not** expose any lyrics endpoint.
* **Unofficial endpoint (`https://spclient.wg.spotify.com/color-lyrics/v2/track/{track_id}`):**
  * **Coverage & sync quality:** Backed by Musixmatch; provides line-synced (and on some tracks word-synced) lyrics tied to a Spotify `track_id`.
  * **Auth & 2025–2026 breakage:** Requires exchanging an `sp_dc` cookie at `https://open.spotify.com/get_access_token` for a Bearer token. In **March 2025**, Spotify added a **TOTP (`Invalid TOTP`)** challenge-response check (`sTime`, `cTime`, rotating secret) to `get_access_token`, breaking simple cookie-to-token exchanges in `librespot` and lyrics wrappers. Maintaining rotating TOTP secrets on-device without a backend is brittle and violates Spotify ToS.

### 6. YouTube Music (Official API vs. Unofficial InnerTube)
* **Official YouTube Data API:** No synced lyrics endpoint.
* **Unofficial InnerTube (`youtubei/v1`):** YouTube Music clients (`SimpMusic`, `OuterTune`, `Metrolist`) can read native timed lyrics (sourced from Musixmatch and LyricFind) via InnerTube browse/lyrics payloads tied to a `videoId`. However, native YTM synced coverage is incomplete, which is why those FOSS clients still integrate **LRCLIB** as a primary or fallback provider.

### 7. Megalobiz, Genius, and LyricFind
* **Megalobiz:** Hosts a crowd-sourced catalog of **hundreds of thousands** of `.lrc` files (far smaller than LRCLIB's 22M+). Offers a public API at `https://api.megalobiz.com/api/public/v1` (`GET /search` with duration matching), allowing **30 req/min (1,000/day)** without a key and **300 req/min (20,000/day)** with a free key ([api.megalobiz.com](https://api.megalobiz.com/api/public/v1)). Fair-use terms restrict to personal/non-commercial use, require linking back to the Megalobiz song page, and prohibit bulk mirroring.
* **Genius:** Official API (`api.genius.com`) returns **metadata and web URLs only—no lyrics text**—and Genius lyrics are **unsynced**. Web scraping violates Genius's ToS (`docs.genius.com`). Not suitable for synced lyrics.
* **LyricFind:** Licensed catalog of millions of tracks (line + word synced), **enterprise-only** with no free or self-serve developer tier and mandatory territory filtering/royalty reporting ([lyricfind.com](https://www.lyricfind.com/)). Not viable for a backend-free, per-user-build app.

---

## Options and Trade-offs

| Source | Catalog Size / Region | Sync Granularity | Auth / Key Needs | Rate Limits | Direct Phone Query (No Backend) | ToS & Breakage Risk |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **LRCLIB** *(Recommended)* | **>22M** tracks; strong Western/global | Line-synced LRC (+ `lyricsfile` word-sync) | None (`User-Agent` header) | ~45–90 req/min per IP | **Yes** | **Low** (MIT server; open API) |
| **Musixmatch (Official)** | **>14M** tracks; broadest global | Line + character rich-sync | API key (commercial contract for full text/sync) | ~2k/day (Free); custom (Paid) | **No** (for full sync without commercial contract) | **Blocked by cost/ToS** (Free = 30% text, no sync) |
| **Musixmatch (Unofficial)** | >14M tracks | Line + rich-sync | Mobile `app_id` token or web HMAC cookie | Unspecified; throttled/blocked | **Yes** (fragile) | **Very High** (`apic-desktop` retired in 2025–2026) |
| **NetEase Cloud Music** | Strongest CJK/Asian; decent pop | Line (LRC) + **Word (YRC)** | None for `/api/song/lyric` | Unspecified | **Partial** (geo-blocks outside China) | **Medium–High** (ToS + IP geo-blocks) |
| **QQ Music** | Strongest CJK/Asian | Line (LRC) + **Word (QRC)** | Static client DES keys | Unspecified | **Poor** (strict China IP checks + DES decryption) | **High** (ToS + geo-blocks + crypto) |
| **Apple Music (Unofficial)** | Broadest mainstream + CJK | **Syllable/Word (TTML)** | Web JWT + subscriber `media-user-token` | Unspecified | **Yes** (if AM subscriber + JWT extraction) | **High** (ToS + rotating web JWT) |
| **Spotify (Unofficial)** | Broadest mainstream (Musixmatch) | Line (+ some word) | `sp_dc` cookie + **TOTP** | Unspecified | **Fragile** (TOTP broke simple flows in Mar 2025) | **High** (ToS + TOTP rotation) |
| **YouTube Music (InnerTube)** | Broad mainstream (Musixmatch/LyricFind) | Line-synced (incomplete) | InnerTube client context | Unspecified | **Yes** (only when YTM is active Service) | **Medium–High** (undocumented API) |
| **Megalobiz** | Hundreds of thousands (crowd-sourced) | Line-synced LRC | Optional free key | 30–300 req/min | **Yes** | **Low–Medium** (personal use + backlink required) |
| **Genius / LyricFind** | Genius: unsynced; LyricFind: millions | Genius: None; LyricFind: Line/Word | Genius: OAuth; LyricFind: Enterprise | LyricFind: Custom | **No** (Genius has no lyrics API; LyricFind enterprise) | **Not viable** |

---

## Risks and Unknowns

* **Catalog overlap could not be verified:** No primary source publishes an exact head-to-head match rate comparing LRCLIB's 22M+ track database against Musixmatch's 14M+ catalog for identical playlists; **Musixmatch's advantage is anecdotal/inferred** from its commercial licensing and curation, whereas LRCLIB's raw track count is larger.
* **Unofficial endpoint longevity:** Musixmatch's `apic.musixmatch.com` mobile endpoint and Spotify's TOTP secret rotation can break at any time without notice; shipping them in a backend-free sideloaded app means users cannot get fixes without rebuilding/updating the app.
* **Needs a hands-on prototype:**
  * Testing **NetEase** `music.163.com/api/song/lyric` hit rates and geo-blocking behavior from your target mobile networks outside mainland China.
  * Verifying whether **LRCLIB** `±2 s` duration matching (`GET /api/get`) has false negatives when switching between Services (e.g., YouTube Music video/audio versions vs. Spotify/Apple Music durations) and whether falling back to `GET /api/search` improves hit rate.

---

## Sources

* LRCLIB API Documentation (`/api/get`, rate limits, `User-Agent`, `±2s` duration matching): https://lrclib.net/docs
* LRCLIB Source Repository & `lyricsfile` word-sync format (`tranxuanthang/lrclib`): https://github.com/tranxuanthang/lrclib
* Musixmatch Developer Portal (pricing tiers, 30% free limit, non-commercial & caching terms): https://developer.musixmatch.com/
* `moehmeni/syncedlyrics` (provider list, Musixmatch `apic-desktop` 56-zero/decoy breakage & issues `#42`, `#55`, `#59`): https://github.com/moehmeni/syncedlyrics
* Spotify `open.spotify.com/get_access_token` March 2025 `Invalid TOTP` breakage (`librespot` / community tracking) & `https://spclient.wg.spotify.com/color-lyrics/v2/track/{track_id}`
* Apple Developer Documentation & Forums (MusicKit `hasLyrics` boolean, lack of public lyrics API, `FB25664234`) & `amp-api.music.apple.com` TTML/`media-user-token` behavior
* NetEase Cloud Music (`https://music.163.com/api/song/lyric`, YRC format) & QQ Music (QRC Triple-DES encryption & mainland IP checks), plus open-source parsers `https://github.com/AlFarrizi-Studio/LiriQo`, `https://github.com/Yudaotor/lyrimuse`, and `https://github.com/hehelp/klyrics`
* Megalobiz Public API (endpoints, rate limits, fair-use policy): https://api.megalobiz.com/api/public/v1
* Genius API Documentation (metadata-only, anti-scraping ToS): https://docs.genius.com/
* LyricFind (enterprise-only licensing, territory restrictions): https://www.lyricfind.com/
* SimpMusic / YouTube Music InnerTube (`youtubei/v1`) timed lyrics & LRCLIB fallback: https://simpmusic.org/

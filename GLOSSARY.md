# Spindle

Spindle turns a phone into an iPod Classic: a click wheel and LCD-style menus for playing music from the user's music services, on iOS and Android.

## Language

### Music sources

**Service**:
A source of music Spindle plays from: Spotify, Apple Music, YouTube Music, or On-Device Files.
_Avoid_: Provider, backend, integration, app

**Active Service**:
The one Service Spindle's menus, search and playback currently draw from. Exactly one Service is active at a time.
_Avoid_: Current source, selected provider

**On-Device Files**:
The Service made of audio files stored on the phone itself, played without any streaming account.
_Avoid_: Local music, local library, downloads

**Tier**:
How deeply Spindle supports a Service on a given platform: Full or Remote. Spindle's menus adapt to the active Service's Tier.
_Avoid_: Support level, mode

**Full**:
The Tier where Spindle both browses the user's library from a Service inside its own menus and controls playback.

**Remote**:
The Tier where Spindle controls what the Service's own app is playing, with little or no library browsing.
_Avoid_: Controller mode, passthrough

# Verification record

Do not mark a stage passed based on an earlier stage. Never attach screen images.

| Stage | Status | Evidence |
| --- | --- | --- |
| Static source/config review | Completed on Windows | See README; not a compiler check |
| Basic macOS device build + IPA | Not run | Add Actions run URL / commit |
| Experimental macOS device build + IPA | Not run | Add Actions run URL / commit |
| Basic free-account signing/install | Not tested | Record signer version and exact errors |
| Inline sample video and glyphs | Not tested | Record device and iOS version |
| PiP foreground/background, counter, pause/resume | Not tested | Record duration and observed behavior |
| Experimental extension signing/install | Not tested | Record errors without account identifiers |
| ReplayKit picker/launch | Not tested | Record countdown and extension visibility |
| Valid ReplayKit screen buffers | Unverified | Exact FRAME_PROBE_PASS message or count-only OSLog |

For every device attempt record date, Git commit, scheme, device model, iOS version, Sideloadly version, Apple account tier (no Apple ID), result and exact non-sensitive error text. A generic broadcast stop is inconclusive. No captured image data belongs in this repository or CI artifacts.

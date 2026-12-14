# Ep 06 rebuild: step 1 notes (14 Dec 2026)

## Files
| What | Path |
|---|---|
| Rough cut | `render/swift_reel_full.mp4` |
| Script, content and narration | `content.json`, `vo_script.txt`, `voice/beats.json`, `voice/narration_el_v4.mp3` (the ElevenLabs take) |
| Swift snippets | `snippets/snippets.json` |
| Typecheck | `snippets/typecheck_harness.swift` |
| Pipeline copy | `pipeline/`, run with `render_rough.py` |
| Fixed demo app | `ios/Ep06GestureLab/` (includes `record_shots.sh`) |
| Simulator QA gate | `qa_sim_clip.py` |
| Shot list | `SIM_SHOTLIST.md` |

## Voice
- One ElevenLabs `eleven_v4` take with voice `r87D0WXtcHeHSXGemluH`: 134.7 s, cost 1,013 credits.
- Credits: 30,036 before the take, 29,023 after (57,054 limit).
- The take was split into 13 beats at faster-whisper word gaps. Word timings come from small.en.

## Typecheck (Swift 6.4.3 Linux toolchain)
- All 7 snippets typecheck verbatim with `-swift-version 5` and `-swift-version 6`. They compile against signature-faithful SwiftUI and UIKit stand-ins, because Linux has no SwiftUI or UIKit SDK.
- Negative control: the same harness rejects the old `target - card.center` code and the old out-of-scope `transaction` code.
- **Not compiled here:** the demo app (`ContentView.swift` and the UI tests). They need Xcode 16 with the iOS 17 SDK, which is step 2 on macOS or Bitrise.

## Rough-cut checks (exact file)
- **Format:** 1080x1920, H.264 High, 60/1 fps CFR.
- **Length:** 8,520 frames, 142.01 s.
- **Decode:** full decode with zero errors.
- **Duplicate frames:** none (0 exact repeats).
- **Near-still runs:** the longest is 1.25 s (`freezedetect` n=0.0005, d=0.5).
- **Loudness:** -13.2 LUFS integrated, LRA 3.5, true peak -1.2 dBFS.
- **Intro vs Ep 5:** best-match frame offset is 0 at every sampled frame. Mean luma difference is 1.8/255; the only differences are the "Ep 6: gesture springs" pill and the arctic_ice sunglasses. SFX envelope correlation is 1.000 (SFX at 0.46 s and 1.82 s).
- **Visual check:** frame grabs every 4 s were viewed in `verify/`.

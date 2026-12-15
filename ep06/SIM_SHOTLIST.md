# Ep 06 · Gesture Springs: simulator shot list (step 2)

Everything below is recorded from real simulator touches driven by XCUITest. Nothing is hand-animated.
The app is in `ios/Ep06GestureLab/` and `record_shots.sh` records every shot. That script:
- runs one UI test per shot inside `xcrun simctl io <udid> recordVideo`
- keeps the raw `.mov`
- writes a 60 fps CFR copy
- runs `qa_sim_clip.py` (full decode, 60 fps, real motion, no long freeze inside the action) plus a contact sheet

A failing test or a failing QA gate stops the script. A dead tap can't produce a usable clip.

**Before any clip goes into the edit:** open the normalized clip and step through the action frame by frame. Confirm that:
- the touch dot appears,
- the card moves with it,
- the card keeps moving after the finger lifts,
- the card settles inside the track.

The QA gate doesn't replace looking.

## Setup for every shot
- **Device:** iPhone 16 Pro simulator (iOS 17 or later), dark appearance, status bar fixed at 9:41.
- **Launch:** arguments `-Scene <name> -Director 1`. Director mode hides the mode picker and the Reset button, so there are no menu taps on camera.
- **Touches:** an in-app touch dot (white with an ice ring) follows the finger on every drag. It's drawn by the app, so it shows up in `simctl` recordings.
- **Lead-in:** each test waits 1.0 s before its first touch. Trim to the slot length in the edit, keeping the first touch and the full settle.
- **Slot:** times are positions in the rough cut `render/swift_reel_full.mp4`. Each slot is the dashed amber SIM box, and the clip replaces it.

| Shot | Beat / rough-cut slot | Clip length needed | Scene / UI test | Gesture | What must visibly move |
|---|---|---|---|---|---|
| **SIM-01** | H1 hook, 2.05–10.57 s (8.5 s) | ~8.5 s (includes the 2 s "guess" hold) | `-Scene hook` (landing ring hidden) / `testShot01_HookFlickLands` | One flick right: 0.12 s press, 70 pt drag at 1400 px/s | Touch dot drags the card. After lift the card **keeps travelling** past the finger, springs, and settles inside the right track bar. Settle completes before the narration says "Guess where it stops". No ring is visible. |
| **SIM-02** (optional; the graphic is used today) | H2 / W1, 10.57–16.86 s (6.3 s) | ~6 s | `-Scene snapback` / `testShot02_SnapBack` | Slow drag right, 100 pt | The card follows the dot, then **springs back to centre** the instant the finger lifts. The X pill returns to 0. |
| **SIM-03** (optional) | A1 answer, 100.89–114.46 s (13.6 s) | ~6 s | `-Scene teleport` / `testShot03_TeleportBug` | Slow drag +80, wait, slow drag +30 | On the second touch the card **jumps** back towards zero and moves only 30 pt: the teleport bug. |
| **SIM-04** | W7, 93.26–100.89 s (7.6 s) | ~7.5 s | `-Scene compare` / `testShot04_CompareLanes` | Flick the UIKit lane card (+70 pt, 1400 px/s), wait 1.6 s, then the same flick on the SwiftUI lane card | **Top lane (UIKit):** the card leaves the finger at throw speed (UIPanGestureRecognizer velocity → relative velocity → UISpringTimingParameters) and lands inside the track. **Bottom lane (SwiftUI):** same flick, same carry and landing (@GestureState + tracksVelocity + same-spring settle). Both cards end at rest. |
| **SIM-05** | S1 showcase, 125.61–134.49 s (8.9 s) | ~8.6 s | `-Scene keep -ShowTarget 1` / `testShot05_SlowDragThenFlick` | Slow drag +45 pt (0.25 s press, slow), wait 1.6 s, then a flick −60 pt at 1600 px/s | **The slow drag lands close to the finger.** The ring shows the clamped prediction. **The second touch starts from where the card rests** (no jump), and the flick carries well past the finger to the left and settles at or inside the left bar. No wobble on either landing. |
| **SIM-06** (optional; the W3 graphic is used today) | W3, 39.16–55.40 s (16.2 s) | ~6 s | `-Scene keep -ShowTarget 1` / `testShot06_ProjectionReveal` | Same flick as SIM-01 | Same throw as the hook, but the **landing ring appears at release** and the card settles on it. This answers the guess. |

## Checks per clip (all must pass before editing)
1. `record_shots.sh` shows the test passed. The assertions check that the card actually moved, the landing is within ±120 pt, and the drag is back to 0.
2. `qa_sim_clip.py` passes: full decode and 60/1 fps on the normalized clip; at least 20 moving raw simctl frames (timestamped, sparse VFR) in the trim window; no freeze over 2.5 s **between separate motion bursts** on the normalized clip (post-settle holds such as SIM-01’s guess beat do not count).
3. A human steps through the normalized clip frame by frame against the "What must visibly move" column. Keep the raw `.mov` next to the normalized clip.
4. The clip carries no audio. Narration comes from the ElevenLabs take already in the rough cut.

## The wobble fix ("Throw & keep") the clips must show
- **Old app:** it rendered `clamp(baseX + drag)`, with `resetTransaction` on one spring (0.62/0.18) and the base on `withAnimation(spring)`. The clamp sat over two values animating on different curves, so the card could wobble on landing.
- **New app:** it renders `base + drag.width` with **no clamp** and clamps only the landing target. The `@GestureState` reset and the base both use the same `release` spring (0.6 / 0.2), and two identical springs started together add up to one smooth curve.
- **Result:** `tracksVelocity` hands the finger's speed into that curve. This is exactly the S7 code on screen.

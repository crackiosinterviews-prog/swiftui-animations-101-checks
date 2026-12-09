# Showcase harness (reusable reel recorder)

SceneKit-free infrastructure for **premium simulator reels**. Verification clips stay in `ep01/recordings/`; showcase clips go to `ep01/showcase/`.

## Add a new episode / topic

1. Create a folder under `ep01/Ep01Verify/ShowcaseEp01/` (copy pattern for `ShowcaseEp02/`, etc.).
2. Implement `ShowcaseScene` types (see `Ep01TwoLaneShowcaseScene.swift`).
3. Register them in the episode's `ShowcaseRegistration.swift`.
4. Add scene IDs to `scripts/ci/record-showcase.sh` `SCENES` array.
5. Use the **same animation APIs** as verified snippets; only layout/chrome changes.

## Launch arguments

| Flag | Meaning |
|------|---------|
| `-Showcase <id>` | Scene (`two_lane`, `gotcha`, `uikit`, `explicit_vs_implicit` for Ep 1) |
| `-ShowcaseAuto` | Enable `ShowcaseDirector` auto-flip during recording |
| `-ShowcaseHold <sec>` | Lead-in hold before first toggle (default `1.5`) |
| `-ShowcaseReps <n>` | Pulse count (default `4`) |
| `-ShowcaseCycle <sec>` | Seconds between pulses (default `2.5`) |

## Record locally (macOS)

```bash
cd ep01/Ep01Verify
./scripts/ci/record-showcase.sh
```

Outputs: `ep01/showcase/*.mov` + `*.png` + `manifest.json`.
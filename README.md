# swiftui-animations-101-checks

Build and simulator checks for the **SwiftUI Animations 101** teaching series (Ep 1: `withAnimation` vs `.animation(_:value:)`).

## Layout

| Path | Purpose |
|------|---------|
| `ep01/snippets/Ep01Snippets.swift` | Verified SDK snippets (source of truth for APIs) |
| `ep01/Ep01Verify/` | XcodeGen project: **Ep01Verify** (QA) + **Ep01Showcase** (reel) |
| `ep01/recordings/` | Plain verification `.mov` / `.png` |
| `ep01/showcase/` | Premium reel `.mov` / `.png` + `manifest.json` |
| `ep01/showcase-harness/` | Reusable scene registry, theme, launch-arg director |
| `ep01/RESEARCH.md`, `ep01/claims.md` | Research artifacts |
| `.github/workflows/ep01-ios-verify.yml` | macOS CI: verify + showcase recordings |

## Verification (macOS)

```bash
cd ep01/Ep01Verify
brew install xcodegen
./scripts/ci/build-and-record.sh
```

Launch args: `-AutoDemo two_lane|gotcha|uikit|…`

## Showcase reels (macOS)

```bash
cd ep01/Ep01Verify
xcodegen generate --spec project.yml --project .
./scripts/ci/record-showcase.sh
```

Launch args: `-Showcase two_lane|gotcha|uikit` with optional `-ShowcaseHold 1 -ShowcaseReps 3 -ShowcaseCycle 4`.

### Adding a new reel (e.g. Airbnb UI)

1. Copy `ShowcaseEp01/` → `ShowcaseEpNN/` with new `ShowcaseScene` types.
2. Register scenes in `ShowcaseEpNN/*Registration.swift`.
3. Add sources + scheme to `project.yml` (or extend **Ep01Showcase** pattern).
4. Append scene IDs to `scripts/ci/record-showcase.sh`.
5. Keep animation calls aligned with verified snippets in `ep01/snippets/`.
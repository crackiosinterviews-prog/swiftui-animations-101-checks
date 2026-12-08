# swiftui-animations-101-checks

Build and simulator checks for the **SwiftUI Animations 101** teaching series (Ep 1: `withAnimation` vs `.animation(_:value:)`).

## Layout

- `ep01/snippets/Ep01Snippets.swift` — episode snippets (real SDK)
- `ep01/Ep01Verify/` — minimal iOS app + XcodeGen spec + CI scripts
- `ep01/RESEARCH.md`, `ep01/claims.md` — research artifacts
- `.github/workflows/ep01-ios-verify.yml` — macOS runner: `xcodebuild`, simulator screen recordings, deployment-target matrix

## Local (macOS)

```bash
cd ep01/Ep01Verify
brew install xcodegen
IPHONEOS_DEPLOYMENT_TARGET=17.0 ./scripts/ci/build-and-record.sh
```

Manual run: open the generated `Ep01Verify.xcodeproj` after `xcodegen generate`.

Recording modes: launch with `-AutoDemo two_lane|gotcha|uikit`.
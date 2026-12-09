# Showcase clips (git-pull friendly)

Simulator recordings from **Ep01 iOS SDK Verify** (`ep01-simulator-recordings` artifact). Large binaries live here so reviewers can `git pull` without Actions artifact auth.

Layout: `run-<GITHUB_RUN_ID>/showcase_<scene>.mov`

- **run-48233514148** — gotcha / uikit / explicit only (interim)
- **run-48238008336** — all four ~13s clips (QA PASS source of truth)
- **run-48240235039** — all four CFR-capped at 14.45s (9720fd1 tooling)
- **run-48256071573** — **two_lane only** (layout fix — full cards, no edge clip)
- **run-48291267331-intel** — **two_lane** from matrix leg `macos-15-intel` (taps PASS; QA layout/duplicate-frame nit)

Normalized CFR clips are `showcase_<scene>.mov`. Simctl captures are `raw/showcase_<scene>.raw.mov` (also in the `ep01-simulator-raw` Actions artifact).

CFR H.264 @ 60 fps, frozen 9:41 status bar — see `../verification-report.json` for QA.
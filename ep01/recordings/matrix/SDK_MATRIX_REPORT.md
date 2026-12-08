# Ep 1 scoped `animation(_:body:)` matrix (SDK verification)

Recordings: `ep01/recordings/matrix/matrix_<cell>.mov` at 60 fps (when simctl supports `--rate=60`).

Toolchain: see `toolchain.txt` and `manifest.json` in this folder.

## How to read curves

| Motion look | Likely driver |
|-------------|----------------|
| Visible overshoot (bouncy) | `.bouncy` / `.smooth` scoped or implicit |
| Slow linear, no overshoot | Root `withAnimation(.linear(duration: 2))` |
| Instant jump | Snap (no transaction / offset-in-body bug) |

## Prior verify clips (Xcode 26.3 / iOS 26.2 sim, before full matrix)

These come from `ep01/recordings/ep01_scoped_*.mov`, not the per-cell matrix folder yet:

| Scenario | Observed | vs H1/H2 |
|----------|----------|----------|
| Plain toggle + `animation(_:body:)` offset only | **Offset and scale both snap** | Matches **H2** (no incoming transaction → body scoped animation does not run) |
| `withAnimation(.bouncy)` + same body offset | **Offset bouncy; scale snaps** | Scoped copy applies once a transaction exists |
| T0-style `.animation(.bouncy, value:)` on offset | **Animates** (control) | Value form unaffected |

After CI matrix clips land, confirm T1–T4 on the **same SDK build** to see whether opacity/scale in body animate while T4 offset snaps (H1) or all body properties snap (H2).

## Per-cell expectations (fill **observed** from matrix clips)

| Cell | Expected | Claims |
|------|----------|--------|
| T0 | Dot offset animates (bouncy), value-driven | control |
| T1 | Opacity animates bouncy | C63+ |
| T2 | Scale animates bouncy | |
| T3 | Shadow animates smooth | |
| T4 | **Offset snaps** on plain toggle | C17, C73 |
| T5 | If linear 2s: offset should follow root (linear) if H1; bouncy if scoped wins (H2) | H1 vs H2 |
| T6 | projectionOffset animates bouncy (workaround) | |
| T7a–T7d | Geometry-ish modifiers animate unless offset-like | |
| T8a/T8b | Text vs Rect offset in body | |
| T9a/T9b | transaction siblings vs body | |
| T10 | Dot bouncy; badge/text linear 2s | C20, C24 |
| T11 | Scale leak bounces with offset | C21, C22 |
| T11b | Scale snaps, offset bounces | C76 |
| T11c | Opacity bouncy; scale snaps | |
| T12a | Flip y only: opacity snaps (watches x) | C80 |
| T12b | Count bump: no scale anim (custom ==) | C80 |
| T12c | First appearance: offset may snap | C80 |
| SDK5 | Compare default `withAnimation` vs `.spring(0.55,1)` | C26–C28, C88 |
| SDK6 | Alternate snap vs spring block (move+scale) | C39, C42–C44, C81 |
| SDK9 | Binding.animation on toggle vs direct set | C35 |

## Key question (T4 / plain toggle)

On **plain** toggle with only `.animation(.bouncy) { offset }` inside the body closure:

- **H1 (offset-specific):** opacity/scale would animate if present; offset alone snaps.
- **H2 (no transaction):** everything inside the body closure snaps without `withAnimation`.

Use T1–T4 together on the same recording pass to decide.
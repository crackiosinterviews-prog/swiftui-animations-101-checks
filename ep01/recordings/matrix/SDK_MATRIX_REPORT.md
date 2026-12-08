# Ep 1 scoped `animation(_:body:)` matrix (SDK verification)

Recordings: `ep01/recordings/matrix/matrix_<cell>.mov` at 60 fps (when simctl supports `--rate=60`).

Toolchain: see `toolchain.txt` and `manifest.json` in this folder.

## Confirmed model: **H1** (plain toggle)

On a **plain** toggle, `.animation(.bouncy) { … }` in the body closure:

- **Snaps:** built-in `.offset`, `.transformEffect` (translate), `.padding`, `transaction(_:body:)` with offset, `.offset` on Text/Rectangle.
- **Animates:** `.opacity`, `.scaleEffect`, `.shadow`, custom `GeometryEffect` (`projectionOffset`).

`.animation(_, value:)` on offset (**T0**) still animates. Scoped body offset (**T4**) snaps while **T1/T2** animate on the same SDK (Bitrise verify build).

## How to read curves

| Motion look | Likely driver |
|-------------|----------------|
| Visible overshoot (bouncy) | `.bouncy` / `.smooth` scoped or implicit |
| Slow linear, no overshoot | Root `withAnimation(.linear(duration: 2))` |
| Instant jump | H1 snap family (layout-ish / offset in body) |

## Per-cell expectations (H1, plain toggle unless noted)

| Cell | Expected (H1) | Claims |
|------|-----------------|--------|
| T0 | Offset animates (bouncy), value-driven | control |
| T1 | Opacity animates bouncy | C63+ |
| T2 | Scale animates bouncy | |
| T3 | Shadow animates smooth | |
| T4 | **Offset snaps** | C17, C73 |
| T5 | Under root linear 2s: discriminate scoped vs inherited transaction | H1 vs timing |
| T6 | **projectionOffset animates** bouncy (workaround) | |
| T7a | Rotation animates bouncy | |
| T7b | **transformEffect translate snaps** | |
| T7c | **Padding snaps** | |
| T7d | Frame width animates bouncy (capsule) | |
| T8a / T8b | **Offset snaps** | |
| T9a | **transaction body offset snaps** | |
| T9b | offset + `transaction(value:)` — offset animates | |
| T10 | Dot bouncy; badge/text linear 2s | C20, C24 |
| T11 | Scale leak bounces with offset | C21, C22 |
| T11b | Scale snaps, offset bounces | C76 |
| T11c | Opacity bouncy; scale snaps | |
| T12a | Flip y only: opacity snaps (watches x) | C80 |
| T12b | Count + render tick: scale snaps (custom `==`) | C80 |
| T12c | Delayed insert: first appearance captured (~1s) | C80 |
| SDK5 | Two lanes: default `withAnimation` vs `.spring(0.55,1)` same flip | C26–C28, C88 |
| SDK6 | Snap outside block vs `springDuration:bounce:` move+scale (60×60 dot) | C39, C42–C44, C81 |
| SDK9 | Alternate smooth toggle vs plain `show.toggle()` (“Set directly” style) | C35 |

## Key question (resolved on SDK)

**H1** holds: offset-in-body is special-cased to snap; opacity/scale/shadow/custom geometry effect in the same body form still animate without `withAnimation` on the button.
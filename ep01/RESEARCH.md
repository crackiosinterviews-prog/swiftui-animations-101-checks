# Ep 1 research: `withAnimation` vs `.animation(_:value:)` (+ UIKit)

SwiftUI Animations 101, Level 1. Researched Tue 8 Dec 2026 (IST). **Research only: nothing rendered, posted or voiced.**
Owner bar: zero factual mistakes. Every claim has an ID `Cn` that maps to a row in `claims.md` (claim | source URL | verified).
Raw sources: `ep01/src/` (Apple doc JSON, WWDC23 10156 and 10158 transcripts, objc.io and Fatbobman copies). Snippets: `ep01/snippets/` (`check.sh`).

NEW STANDING RULE applied: every episode has a UIKit vs SwiftUI comparison. Section 4 is that comparison; Section 5 puts it in the reel.

---

## 0. TL;DR

- **Angle:** one state toggle, two ways. `withAnimation` carries the animation with the *state change* (everything that changes animates). `.animation(_:value:)` attaches it to *one view* (only that subtree animates, only when that value changes). Both just write `Transaction.animation` (C1, C3, C8).
- **Question (matches the teaser's last line, "which one is scoped to a view?"):** "Which one is scoped to a single view: `withAnimation` or `.animation(value:)`?"
- **Answer in 4 beats:** (1) `.animation(value:)` is the view-scoped one. (2) `withAnimation` is explicit: every animatable change from that state change. (3) Both present: the implicit one wins inside its own view (C20). (4) The version without `value:` was deprecated because it animated whatever changed inside it (C12-C14).
- **UIKit in 2 lines:** UIKit is imperative: `UIView.animate { view.center = ... }` is the analogue of `withAnimation` (a block, can touch many views, C38-C39); there is no per-view implicit modifier. Springs take the same two numbers on both sides: SwiftUI `.spring(duration:bounce:)`, UIKit `UIView.animate(springDuration:bounce:...)` (iOS 17), and on iOS 18 `UIView.animate(_ animation: SwiftUI.Animation)` lets one SwiftUI `Animation` drive UIKit views (C50, C51).
- **Reel gotcha:** `.animation(_:value:)` is not a fence. Anything written *before* it in the modifier chain that changes in the same update also animates. Fix on iOS 17+: `.animation(_:body:)`.
- **Items to keep OUT of the reel (other levels own them):** `disablesAnimations` / `.transaction {}` / completion handlers (Ep 8), spring physics and interruption (Ep 2), insertion/removal (Ep 3). They are researched below as reference only.

### Flagged uncertainties (details in Section 9)
1. **Min iOS of `animation(_:value:)`**: Apple docs say iOS 13.0; `teaser_plan.md` says "iOS 15+". Unresolvable without the SDK. Show no number.
2. **WWDC23 slide code `UIView.animate(duration:bounce:)` is not the real label.** Real: `animate(springDuration:bounce:...)`.
3. **UIKit interruption story is contradictory in Apple's own text** (doc for `beginFromCurrentState` vs WWDC14 additive animations). Keep it out of the reel.
4. **No Apple SDK / device on the box.** Snippets are parse-checked and stub-type-checked only. None of the gotcha behaviour was *run*. Run the snippets in Xcode (iOS 18 or 26 simulator) before render.
5. Default animation is "a smooth spring" (Apple doc: response 0.55) and **not** `.smooth` (response 0.5 per a Fatbobman dump). Do not say "default equals smooth".

---

## 1. Precise mental model

### 1.1 Transaction is the carrier
- Every state change opens an update with a **Transaction**: "a dictionary SwiftUI uses to implicitly propagate all the context for the current update, most notably the animation". It flows down the view tree like Environment and is **discarded at the end of the update** (C4). WWDC23 10156: https://developer.apple.com/videos/play/wwdc2023/10156/
- Animatable attributes (e.g. `scaleEffect`, `offset`, `opacity`) look at the transaction; if it has an animation they copy it and interpolate old to new (C6). Built-in attributes do this off the main thread without calling your view code (C7).
- `withAnimation` "is just a thin wrapper around `withTransaction`" (C3). Apple doc: it "sets the given Animation as the animation property of the thread's current Transaction" (C1): https://developer.apple.com/documentation/swiftui/withanimation(_:_:)
- The root transaction for a state change "comes from the binding that changed, plus any global values set by `withTransaction` or `withAnimation`" (C5): https://developer.apple.com/documentation/swiftui/transaction

### 1.2 Explicit: `withAnimation { state change }`
- Signature (C2): `func withAnimation<Result>(_ animation: Animation? = .default, _ body: () throws -> Result) rethrows -> Result`. iOS 13+.
- Scope = **the state change**, not a view. Every animatable attribute whose value changes because of mutations inside the closure sees the animation. Per Fatbobman's tracing, the transaction is dispatched from the root to every branch that changes (C60, secondary).
- Not a view modifier; it lives in event code (button action, task, callback).

### 1.3 Implicit: `.animation(_:value:)`
- Signature (C10): `nonisolated func animation<V>(_ animation: Animation?, value: V) -> some View where V : Equatable`. https://developer.apple.com/documentation/swiftui/view/animation(_:value:)
- "Applies the given animation to this view when the specified value changes" (C8). `nil` animation means the view doesn't animate.
- Mechanics: it rewrites the transaction for the **subtree it wraps** and "will only write the animation into the transaction if the value has changed" (C9).
- **Position matters.** The transaction flows outer to inner, so an `.animation` modifier affects the modifiers written *before* it (above it in code). The nearest one after a given modifier wins. Apple's own example: `scaleEffect` then `.animation(.bouncy)` then `shadow` then `.animation(.smooth)` gives scale = bouncy, shadow = smooth (C21, my phrasing of WWDC23's example, flagged as inference).

### 1.4 Both present: who wins?
- **Inside the implicit modifier's subtree, the implicit animation wins**; elsewhere the explicit one applies (C20). objc.io: "the implicit animation takes precedence... the root transaction carries the explicit animation, but for the subtree with the implicit animation, the transaction's animation is overwritten": https://www.objc.io/blog/2021/11/25/transactions-and-animations/
- Nuance: `.animation(_:value:)` only overrides when *its* `value` changed in this update (C9). If that value didn't change, the explicit animation passes through untouched.
- To make the explicit animation win, the explicit side sets `Transaction.disablesAnimations = true`: then `.animation(...)` modifiers don't insert animations (C23, C24). Ep 8 territory; reference only.

### 1.5 iOS 17 scoped variant `.animation(_:body:)`
- Signature (C18): `func animation<V>(_ animation: Animation?, @ContentBuilder body: (PlaceholderContentView<Self>) -> V) -> some View where V : View`. iOS 17+. https://developer.apple.com/documentation/swiftui/view/animation(_:body:)
- "Applies the given animation to all animatable values within the `body` closure"; modifiers outside `body` keep the incoming transaction (C17, C19).
- Apple's example: `MyView(isActive: isActive).animation(.easeInOut) { content in content.opacity(isActive ? 1.0 : 0.0) }`.
- Siblings: `transaction(_:body:)` and `transaction(value:_:)` (iOS 17, C36).

### 1.6 Default animation
- `Animation.default` is `spring(response: 0.55, dampingFraction: 1.0, blendDuration: 0.0)`; **before iOS 17 / macOS 14 / tvOS 17 / watchOS 10 it is `easeInOut`** (C26). https://developer.apple.com/documentation/swiftui/animation/default
- WWDC23: "we made a smooth spring the new default when you use a bare `withAnimation` in iOS 17" (C27).
- Trap (flag U5): Fatbobman's dump of `.smooth` prints `FluidSpringAnimation(response: 0.5, dampingFraction: 1.0)`, vs Apple's 0.55 for default (C28). Same family (critically damped), different number. Say "a smooth spring", never "`.smooth` is the default".
- `Animation.default` only equals other `default` instances, not an identical spring built by hand (Apple doc on `default`).

### 1.7 Why `.animation(_:)` without `value:` was deprecated
- Apple: introduced iOS 13.0, **deprecated iOS 15.0**, message "Use `withAnimation` or `animation(_:value:)` instead." (C12). The page says to use it "on leaf views rather than container views... calling `animation(_:)` on a container view can lead to unbounded scope" (C13). https://developer.apple.com/documentation/swiftui/view/animation(_:)
- Why (C14, secondary): without a value it rewrites the subtree's transaction on **every update**, so first appearance, rotation/size changes and unrelated state all animate. objc.io: "it will animate every time anything changes... once your app becomes large enough, these animations will inevitably happen when you don't want them". WWDC23 10156 frames the same thing as "accidental animations" (C15).
- Careful wording (C16): there is a second `animation(_:)` for `Self: Equatable` views on the same overload page that is not marked deprecated. Say "the **unconstrained** `animation(_:)` is deprecated".
- Apple never publishes a longer rationale than the above.

---

## 2. Interview questions with crisp answers

| # | Question | Crisp answer (senior) |
|---|---|---|
| Q1 | `withAnimation` vs `.animation(_:value:)`? | Both write `Transaction.animation`. `withAnimation` (explicit) sets it at the root for one state change, so every animatable change that state change causes animates. `.animation(_:value:)` (implicit) rewrites the transaction for its own subtree, only when `value` changed. Event code uses the first, a view declares the second. (C1, C3, C8, C9) |
| Q2 | Why was `.animation(_:)` without `value:` deprecated? | iOS 15. It overwrote the transaction for its subtree on every update, so unrelated changes animated; Apple's doc calls the scope "unbounded" and says to use it on leaf views only. Replaced by `animation(_:value:)` or `withAnimation`. (C12-C15) |
| Q3 | Both on the same change: which wins? | The implicit modifier wins inside its own subtree, if its `value` changed; outside it the explicit animation applies. `Transaction.disablesAnimations` lets explicit win. (C20, C23, C24) |
| Q4 | What is the default animation? | A spring since iOS 17 (`spring(response: 0.55, dampingFraction: 1.0)`); `easeInOut` before. (C26, C27) |
| Q5 | What is a Transaction? | The per-update dictionary SwiftUI propagates down the tree, carrying the animation and other update context. It is discarded after the update. `withAnimation` wraps `withTransaction`. (C3, C4) |
| Q6 | Why can `.animation(_:value:)` still animate the wrong thing? | It affects everything before it in the chain that changes in the same update; with arbitrary child content it can leak. Move it next to the animatable modifier, or use iOS 17 `animation(_:body:)`. (C17, C19, C21) |
| Q7 | How do you run code when an animation finishes? | iOS 17: `withAnimation(_:completionCriteria:_:completion:)`; completion fires exactly once; `.logicallyComplete` (default) can fire while the spring is still in its long tail, `.removed` waits for the end. (C30, C31) Ep 8. |
| Q8 | What does `$flag.animation()` do? | Returns a new `Binding` that performs the animation when the value changes through it. Writes to the underlying state that bypass the binding don't use it. (C33, C35) |
| Q9 | UIKit equivalent? | `UIView.animate(...) { }` blocks (explicit, may touch many views); iOS 17 adds `animate(springDuration:bounce:...)`; iOS 18 adds `UIView.animate(_ animation: SwiftUI.Animation, changes:completion:)`. (C37-C42, C50) |
| Q10 | Why are springs the default? | Continuity of position and velocity; interruption keeps velocity. (WWDC23 10158.) Ep 2 owns this. |
| Q11 | How do you animate a UIKit view inside `UIViewRepresentable`? | iOS 18: `context.animate { ... }` reads the current transaction's animation; if the transaction isn't animated the changes run inline. (C55) |

---

## 3. Senior-level gotchas (minimal repro for each)

All snippets live in `snippets/Ep01Snippets.swift` (parse + stub type-check only; **not run**).

### G1. `.animation(_:value:)` is not a fence (RECOMMENDED for the reel)
```swift
struct LeakyDot: View {
    @State private var isOn = false
    @State private var big = false               // unrelated state
    var body: some View {
        VStack {
            Circle()
                .scaleEffect(big ? 1.6 : 1)      // inherits the spring when both change in one update
                .offset(x: isOn ? 120 : 0)
                .animation(.bouncy, value: isOn)
            Button("Both") { isOn.toggle(); big.toggle() }
        }
    }
}
```
Expected (from WWDC23 + Fatbobman, **not run by me**): scale animates with the bouncy spring even though only `isOn` is watched. Fix (iOS 17+, C17-C19):
```swift
Circle()
    .scaleEffect(big ? 1.6 : 1)          // snaps
    .animation(.bouncy) {
        $0.offset(x: isOn ? 120 : 0)     // only this animates
    }
```
Older-OS fix: move `.animation(_:value:)` directly after the modifier it should drive. Fatbobman reports an `offset` quirk where some animatable components don't get the right transaction (iOS 17 beta era); I could not re-test it, so keep the reel on `scaleEffect`/`offset` as shown and run it before render.

### G2. `Binding.animation`
```swift
Toggle("Show", isOn: $show.animation(.smooth))   // writes THROUGH this binding animate
Button("Set directly") { show = true }           // plain write: no animation from the binding
if show { Text("Hello") }                        // (insertion needs a transition: Ep 3)
```
Reason (C5, C35, inference): the transaction's root comes from "the binding that changed". Apple documents `Binding.animation(_:)`: "Specifies an animation to perform when the binding value changes" (C33). Cross-check: Hacking with Swift (C34). Ep boundary: the `if show` insertion needs a transition (Ep 3).

### G3. `withAnimation` completion (iOS 17)
```swift
withAnimation(.smooth) {
    moved.toggle()
} completion: {
    done = true                                    // exactly once
}
// .removed waits for the full end: withAnimation(.smooth, completionCriteria: .removed) { ... } completion: { ... }
```
Facts: fires exactly once; fires right after `body` if nothing animated; `.logicallyComplete` "may still be in its long tail"; WWDC23 10158: completion uses perceptual duration, not settling duration (C30, C31, C32). Gotcha for seniors: a state change with no animatable consequence calls completion immediately. Ep 8 owns this.

### G4. Disabling: `Transaction.disablesAnimations`, `.transaction {}`, `.animation(nil, value:)`
```swift
Circle().offset(x: isOn ? 120 : 0).transaction { $0.animation = nil }   // ignore anything flowing in
Circle().offset(x: isOn ? 120 : 0).animation(nil, value: isOn)          // nil for this value
var t = Transaction(); t.disablesAnimations = true                       // implicit .animation(...) won't insert
withTransaction(t) { isOn.toggle() }
```
Facts: `animation(nil)` means "the view doesn't animate" (C8). `disablesAnimations` stops `.animation` modifiers from inserting animations; "disablesAnimations" is a misleading name since it does not disable the transaction's own animation (C23, C24). `.transaction { }` doesn't check the flag, so the developer decides. UIKit analogue: `UIView.performWithoutAnimation` / `setAnimationsEnabled(_:)` (C40). Ep 8 owns the deep dive.

---

## 4. UIKit vs SwiftUI

### 4.1 The same demo (a dot moves and scales)

**SwiftUI explicit** (iOS 17 for `.spring(duration:bounce:)` and `.bouncy`):
```swift
withAnimation(.spring(duration: 0.5, bounce: 0.3)) {
    isOn.toggle()          // state drives offset + scaleEffect
}
```
**SwiftUI implicit** (the view declares it):
```swift
Circle()
    .scaleEffect(isOn ? 1.6 : 1)
    .offset(x: isOn ? 120 : -120)
    .animation(.spring(duration: 0.5, bounce: 0.3), value: isOn)
```
**UIKit, iOS 17+ (same two numbers):**
```swift
UIView.animate(springDuration: 0.5, bounce: 0.3) {
    dot.center.x = moved ? 240 : 40
    dot.transform = moved ? CGAffineTransform(scaleX: 1.6, y: 1.6) : .identity
}
```
**UIKit, before iOS 17** (iOS 7+, damping ratio + initial velocity; classic curve version is iOS 4+, default ease-in-out):
```swift
UIView.animate(withDuration: 0.6, delay: 0, usingSpringWithDamping: 0.7,
               initialSpringVelocity: 0, options: [.beginFromCurrentState]) { dot.center.x = 240 }
```
**iOS 18 bridge: a SwiftUI `Animation` on a UIKit view** (needs `import SwiftUI`):
```swift
UIView.animate(.spring(duration: 0.5, bounce: 0.3)) {   // or .bouncy, .smooth, .interactiveSpring, a CustomAnimation
    dot.center.x = moved ? 240 : 40
} completion: { print("done") }                         // () -> Void, no Bool
```
Apple's own side-by-side of the same spring in SwiftUI, UIKit and AppKit: https://developer.apple.com/documentation/swiftui/unifying-your-app-s-animations (C51, C61).

### 4.2 Comparison table

| Axis | SwiftUI | UIKit | Source |
|---|---|---|---|
| Programming model | Declarative: state in, view out; the animation rides in the Transaction | Imperative: you set view properties inside an animation block; changes outside the block are immediate | C4, C38, C39 |
| "Explicit" | `withAnimation { state }` (scope = the state change) | `UIView.animate(...) { }` class method, "not tied to a single view" | C1, C38 |
| "Implicit, per view" | `.animation(_:value:)`, `.animation(_:body:)` | No view-level equivalent in UIView's public API (analysis, not a quoted claim); CALayer has its own implicit animations, a different mechanism | C58 (naming only), U7 |
| Springs | `.spring(duration:bounce:)` (iOS 17; older `response`/`dampingFraction`), presets `.smooth` `.snappy` `.bouncy` | `UIView.animate(springDuration:bounce:...)` (iOS 17; older `usingSpringWithDamping`/`initialSpringVelocity`), `CASpringAnimation(perceptualDuration:bounce:)` (iOS 17) | C27, C41-C44, C46 |
| Default | A spring on iOS 17+, `easeInOut` before | `animate(withDuration:animations:)` is ease-in-out; iOS 17 `animate { }` with no arguments gives the system-default spring | C26, C37, C43 |
| Completion | `withAnimation(...completion:)` iOS 17, `() -> Void`, fires once | `completion: (Bool) -> Void` where the Bool says whether it finished | C30, C41, C42, C54 |
| Disable | `.animation(nil, value:)`, `.transaction`, `disablesAnimations` | `UIView.performWithoutAnimation`, `UIView.setAnimationsEnabled(_:)` | C40 |
| Mid-flight change | SwiftUI springs merge and keep velocity; timing curves add | `UIViewPropertyAnimator`: pause, scrub (`fractionComplete`), reverse, continue; iOS 8 additive animations; `beginFromCurrentState` | C29, C47, C48, C49 |
| Under the hood | No `CAAnimation`; animates presentation values directly (bridge case), runs on a background thread in your process | Generates a `CAAnimation` added to the layer | C52, C53 |
| Cross-framework | iOS 18: pass the same `Animation` to both; in sync | `UIView.animate(_:changes:completion:)`, `context.animate` in representables | C50, C51, C55 |

### 4.3 Fair take (for the reel, attributed)
- Apple's own framing (WWDC24 10145): "Being more functional than imperative, **SwiftUI is generally better equipped to handle a continuously changing world**" (C56). Use as a quote, don't paraphrase it into "UIKit can't".
- UIKit strengths that are real and documented: `UIViewPropertyAnimator` gives pause, scrub and reverse (C47); you hold the view instances; zero re-evaluation of a body.
- The honest one-liner: **declarative animation travels with state; imperative animation is a block you run.** Same springs, same two numbers.
- Do **not** claim "UIKit animations aren't interruptible" (false: iOS 8 additive animations and `UIViewPropertyAnimator`). Keep interruption for Ep 2.

### 4.4 Bridge caveats from Apple (C50-C55)
- Import SwiftUI at the call site.
- Does not create a `CAAnimation`; animates presentation values directly; if your code touches `CALayer` animations, keep that in mind.
- "SwiftUI animations aren't compatible with `UIViewPropertyAnimator` or `UIView` keyframe animations."
- Retargeting keeps velocity: call `UIView.animate(.spring)` again mid-flight (`.interactiveSpring` while dragging, `.spring` on end).
- Representables: `context.animate { }` (iOS 18) reads the current transaction's animation; the code is valid whether or not the update is animated.

---

## 5. Recommended reel angle

**Demo (the one visual that shows the difference best):** a phone-less dark stage, two lanes, **one tap toggles `isOn`** in both. In each lane a dot slides and scales, and a small "ON" badge beside it changes opacity.
- Lane A, `withAnimation`: dot **and** badge animate together.
- Lane B, `.animation(_:value:)` on the dot only: dot animates, badge **snaps**. Show a thin outline around the dot labelled "scope".
This is also the shape the teaser plan promised for Ep 1 ("a card slides and a second card fades when you tap, two ways").

**Context line (before the question):** "In SwiftUI, an animation rides along with the state change, inside a Transaction. Two APIs can put one there."

**Question (13 words, SOP limit 15):** "Which one is scoped to a single view: `withAnimation`, or `.animation(value:)`?" Keep the teaser promise ("which one is scoped to a view? A or B?").

**Answer beats (4):**
1. `.animation(value:)`: it animates one view, only when that value changes.
2. `withAnimation`: explicit; every animatable change from that state change animates.
3. Use both and the animation modifier wins inside its own view.
4. The version without `value:` is deprecated: it animated whatever changed inside it.

**Code card (SwiftUI, ≤32 chars per line, 4 lines each):**
```swift
// explicit: the state change
withAnimation(.bouncy) {
    isOn.toggle()
}
```
```swift
// implicit: the view
Circle()
    .offset(x: isOn ? 120 : 0)
    .animation(.bouncy, value: isOn)
```
**Code card (UIKit):**
```swift
UIView.animate(
    springDuration: 0.5,
    bounce: 0.3
) {
    dot.center.x = 240
}
```
**Bridge chip (iOS 18):**
```swift
UIView.animate(.bouncy) {
    dot.center.x = 240
}
```
Min iOS chips: `withAnimation` iOS 13, `.animation(_:value:)` (no number, flag U1), `.bouncy` iOS 17, `UIView.animate(springDuration:bounce:)` iOS 17, bridge iOS 18, `.animation(_:body:)` iOS 17.
Parity note: the code cards use `.bouncy` for compactness; Apple does not publish `.bouncy`'s numbers, so do **not** say "`.bouncy` equals bounce 0.3". If you want numeric parity on screen, use `.spring(duration: 0.5, bounce: 0.3)` on both sides (that version is in `Ep01Snippets.swift`).

**Gotcha beat (G1):** "`.animation(value:)` is not a fence. It animates everything above it that changed in the same update. On iOS 17, `animation(_:body:)` scopes it." Visual: a second dot's scale also bounces (wrong), then snaps after the fix.

**Voiceover draft (spoken forms; 133 words; SOP target 100-130, cap 170; trim by dropping line 4, which also lives on a brief card):**
1. HOOK: "One tap. Two ways to animate."
2. CONTEXT: "In SwiftUI, an animation rides along with the state change, inside a Transaction. Two APIs can put one there."
3. QUESTION: "Which one is scoped to a single view? With animation, or animation, value?"
4. PAUSE: "Pause and guess."
5. ANSWER: "Animation, value. It animates one view, only when that value changes. With animation is explicit: every animatable change from that state change animates. Use both, and the animation modifier wins inside its view."
6. (optional) "That's why the bare version was deprecated. It animated whatever changed inside it."
7. UIKIT: "UIKit is imperative: you run a block and set properties inside it. Same spring numbers: duration and bounce. And on iOS eighteen, a UIView can take a SwiftUI animation directly."
8. GOTCHA: "Gotcha. Animation, value is not a fence. It animates everything above it that changed in that update. On iOS seventeen, animation, body scopes it."
9. CTA: "Follow for level two: springs."

**Cover title options:** "One Tap, Two Animations", "Which One Is Scoped?" (cover must avoid `<`/`>` and @-words per theme.md).

---

## 6. Pronunciation check list (ElevenLabs clone r87D0WXtcHeHSXGemluH, eleven_v4)

Known from the teaser QA (`teaser/pronunciation_qa.txt`, two ASR passes): "withAnimation" said as "with animation" passed; "SwiftUI" passed; "scoped" was an ASR-risk word (v1 transcript heard "coped", v2 passed); "Metal" once heard as "mental". **I did not generate any audio; everything below is a suggestion that still needs the ASR gate.**

| Term | Risk | Script spelling (spoken form) | Note |
|---|---|---|---|
| `UIKit` | "you-ick-it", "U-I-kit" run together | `U I Kit` | Existing lexicon (edge-tts era) uses "U, I, Kit"; for ElevenLabs the plain spaced form is safer than commas |
| `SwiftUI` | "swift you eye" | `SwiftUI` (as written; passed) | Fall back to `Swift U I` only if ASR flags |
| `withAnimation` | one word | `with animation` | Proven in teaser |
| `.animation(_:value:)` | reads punctuation | `animation, value` or "animation with a value"; never say "underscore colon" | The comma gives a natural beat |
| `.animation(_:body:)` | same | `animation, body` | |
| `UIView.animate` | "you-view" | `U I View animate` (drop "dot") | Existing lexicon: UIView => "U I View" |
| `UIViewPropertyAnimator` | very long | avoid speaking; if needed `U I View Property Animator` | Show on screen only |
| `iOS 17` / `iOS 18` | "eye-oh-ess seventeen" vs "i O S 17" | `iOS seventeen`, `iOS eighteen` (existing lexicon: "i O S") | Spell numbers out |
| `deprecated` | mispronounced "depreciated" | `deprecated`; fallback `dep-reh-cay-ted` | **Check** |
| `scoped` | heard "coped" | `scoped`; fallback "limited to one view" | Precedent from teaser |
| `Transaction` | fine | `Transaction` | |
| `Equatable` | rare | avoid speaking | |
| `implicit` / `explicit` | "im-plissit" | as written | Listen |
| `retarget` | "re-target" vs "ree-tarjit" | avoid or `re-target` | Ep 2 word |
| `bouncy` | fine | as written | |
| `CAAnimation` | letters | `C A Animation` | Probably not spoken |
| `Core Animation` | fine | as written | |
| `Binding` | fine | `Binding` | |
| `disablesAnimations` | camelCase | `disables animations` | Not in the reel; Ep 8 |
| `WWDC` | fine | `W W D C` | |

Rules: spoken forms go to TTS only; on-screen captions keep the code spelling (`hf_kit/pronunciations.json` convention). Run both ASR passes on the isolated clips for `UIKit`, `deprecated`, `scoped`, `animation, value`, `iOS eighteen`.

---

## 7. Overlap check vs `teaser_plan.md`

| Level | Owns | Ep 1 boundary |
|---|---|---|
| **1 (this)** | Transactions: explicit vs implicit, scope, precedence, why `value:` | Core. |
| 2 Springs | `spring(duration:bounce:)`, bounce range, perceptual duration, velocity preservation, **interruption**, presets | Ep 1 may *use* `.bouncy` / `duration: 0.5, bounce: 0.3` as a parameter and say "same two numbers in UIKit". It must **not** explain bounce, perceptual vs settling duration, or demo mid-flight interruption. The UIKit-vs-SwiftUI **interruption** comparison (`UIViewPropertyAnimator`, additive animations, bridge retargeting) belongs to Ep 2. |
| 3 Transitions | insertion/removal, `.transition`, `.asymmetric` | Ep 1 must not claim `withAnimation` animates `if` insertion/removal; avoid `if` demos. Gotcha G2's `if show` is research-only. |
| 4 Matched geometry | hero animations | none |
| 5 Animatable | `animatableData`, custom conformances, off-main-thread cost | Ep 1 may only repeat "built-in attributes animate without calling your code" if needed; avoid. |
| 6 Phase/keyframe | multi-step | none |
| 7 Scroll | scrollTransition | none |
| **8 Custom curves** (C25) | `CustomAnimation`, **`Transaction` overrides (`disablesAnimations`, `transaction {}`), completion handlers** | The user asked for these as gotchas. Ep 1 should only *name* the Transaction (concept) and show G1. G3/G4 are in this file for Ep 8 reuse; if one line is needed in Ep 1, use "Transaction can also disable animation: Level 8". Keep `withAnimation` completion out of Ep 1. |
| 9 TimelineView/Canvas | time-driven | none |
| 10 Shaders | GPU, ties back to Series 1 render server | Keep UIKit `CAAnimation`/render-server claims out of Ep 1 (Series 1 Ep 8 finale owns that). |

Other consistency checks:
- Teaser's last spoken line: "Tomorrow's question, which one is scoped to a view? A or B?" so the Ep 1 question must be the scope question. Done.
- Teaser Level 1 line: "Level one, with animation. Wrap a state change and it animates. Smooth UI in one line." Ep 1 should open with the `withAnimation` one-liner, which the angle does.
- `teaser_plan.md` row 1 says "value form iOS 15+": see flag U1; if this table is reused in the caption, drop the number.
- `posted_topics.txt` / Series 1: no earlier episode covers animation. No duplication.
- The overlap gate in SOP.md (item 13) is the *visual* overlap gate (text/box collisions); it is separate from this content-overlap check and still must run on the built composition.

---

## 8. Verification log

- Apple doc JSON (developer.apple.com/tutorials/data/documentation/...) read for: `withAnimation` (both), `animation(_:value:)`, `animation(_:)` (+ deprecated overload), `animation(_:body:)`, `Transaction`, `disablesAnimations`, `addAnimationCompletion`, `withTransaction`, `transaction(_:)`, `transaction(_:body:)`, `transaction(value:_:)`, `Binding.animation`, `AnimationCompletionCriteria` (+ both cases), `Animation.default`, `Animation.spring(duration:bounce:blendDuration:)`, `Spring`, `UIView.animate` (4 overloads incl. iOS 17 and iOS 18), `performWithoutAnimation`, `setAnimationsEnabled`, `UIViewPropertyAnimator`, `UISpringTimingParameters`, `CASpringAnimation`, `UIViewRepresentableContext.animate`. Saved in `ep01/src/*.json`; render with `render_doc.py`.
- WWDC transcripts read in full: 10156 "Explore SwiftUI animation", 10158 "Animate with springs", 10145 "Enhance your UI animations and transitions" (WWDC24); "What's new in UIKit" 10055 via search excerpt; Apple article "Unifying your app's animations" read in full.
- Compile status (C62): `snippets/check.sh`. (1) `swiftc -parse` on the real-SDK file: PASS. (2) Negative control (broken brace): FAILS as expected. (3) `swiftc -typecheck` against `stubs.swift` whose signatures were transcribed from the Apple doc JSON: PASS. (4) Negative control (wrong label `duration:` instead of `springDuration:`): FAILS as expected. **There is no SwiftUI/UIKit SDK on this Linux box (swiftc 6.4.3), so nothing was compiled against the real SDK and no snippet was run.** The stub check validates my call sites against the *documented* signatures only.

---

## 9. Contradictions and uncertainties (flagged, not guessed)

- **U1 (C11): Availability of `animation(_:value:)`.** Apple doc JSON: iOS 13.0. `teaser_plan.md` row 1: "value form iOS 15+". The plan itself says doc availability metadata is unreliable (e.g. `Animation.smooth` shows 13.0; WWDC23 says iOS 17). It shipped in the Xcode 13 SDK; whether the symbol is back-deployed to iOS 13 can't be confirmed without the `.swiftinterface`. **Action:** put no minimum on screen for this API; if a number is wanted, ask Shaunak to check a deployment-target-13 project in Xcode.
- **U2 (C45): WWDC23 10158 slide code** shows `UIView.animate(duration: 0.6, bounce: 0.2)` and `CASpringAnimation(perceptualDuration:bounce:)`. The shipping UIView label is `springDuration:` (Apple doc). Use the doc.
- **U3 (C48, C49): UIKit mid-flight behaviour.** `UIView.AnimationOptions.beginFromCurrentState` doc: without it "all in-flight animations are allowed to finish before the new animation is started." WWDC14 236 (secondary transcript): since iOS 8 animations are additive and preserve velocity, and `beginFromCurrentState` restarts from the presentation value. These read differently. Avoid stating the UIKit interruption rule in the reel; Ep 2 must test on device.
- **U4 (C22, C62): Not executed.** G1 (accidental animation), G2 (`Binding.animation`), G4 (disabling) behaviours rely on Apple's WWDC text plus objc.io/Fatbobman, not on my run. Fatbobman also reports an `offset` + `.animation(value:)` transaction quirk from an iOS 17 beta; unknown whether it persists on iOS 18 / 26 / 27. **Run `Ep01Snippets.swift` in Xcode before the demo is built.**
- **U5: "default equals smooth".** Apple: default = `spring(response: 0.55, dampingFraction: 1.0)`; a `.smooth` dump shows response 0.5. Don't equate them.
- **U6 (C16): Two `animation(_:)` overloads.** Only the unconstrained one is deprecated per the page I read; the `Self: Equatable` overload is not marked. Say "unconstrained".
- **U7: "UIKit has no per-view implicit modifier"** is my analysis of the public UIView API, not an Apple quote. Soften on screen (the voiceover draft avoids it).
- **U8: `.bouncy` numeric values** aren't in Apple's docs; don't state them.
- **U9: iOS 26/27.** I found nothing in the WWDC26 pages saved in `src/` that changes these APIs. iOS 26 added `UIViewPropertyAnimator.flushUpdates` (C59) which touches UIKit animation scopes; not researched.
- **U10: "why deprecated"** is Apple's "unbounded scope" wording + WWDC23's "accidental animations" + objc.io's explanation. Apple has no longer public rationale.

---

## 10. Sources (all URLs)

Apple docs (SwiftUI)
- https://developer.apple.com/documentation/swiftui/withanimation(_:_:)
- https://developer.apple.com/documentation/swiftui/withanimation(_:completioncriteria:_:completion:)
- https://developer.apple.com/documentation/swiftui/view/animation(_:value:)
- https://developer.apple.com/documentation/swiftui/view/animation(_:)
- https://developer.apple.com/documentation/swiftui/view/animation(_:body:)
- https://developer.apple.com/documentation/swiftui/transaction , /transaction/disablesanimations , /withtransaction(_:_:) , /view/transaction(_:) , /view/transaction(_:body:) , /view/transaction(value:_:)
- https://developer.apple.com/documentation/swiftui/animation/default , /animation , /binding/animation(_:) , /animationcompletioncriteria
- https://developer.apple.com/documentation/swiftui/unifying-your-app-s-animations
- https://developer.apple.com/documentation/swiftui/uiviewrepresentablecontext/animate(changes:completion:)

Apple docs (UIKit / Core Animation)
- https://developer.apple.com/documentation/uikit/uiview/animate(withduration:animations:)
- https://developer.apple.com/documentation/uikit/uiview/animate(withduration:delay:usingspringwithdamping:initialspringvelocity:options:animations:completion:)
- https://developer.apple.com/documentation/uikit/uiview/animate(springduration:bounce:initialspringvelocity:delay:options:animations:completion:)
- https://developer.apple.com/documentation/uikit/uiview/animate(_:changes:completion:)
- https://developer.apple.com/documentation/uikit/uiview/performwithoutanimation(_:) , /setanimationsenabled(_:)
- https://developer.apple.com/documentation/uikit/uiviewpropertyanimator , /uispringtimingparameters/init(duration:bounce:initialvelocity:)
- https://developer.apple.com/documentation/quartzcore/caspringanimation/init(perceptualduration:bounce:)
- https://developer.apple.com/library/archive/documentation/WindowsViews/Conceptual/ViewPG_iPhoneOS/AnimatingViews/AnimatingViews.html
- https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/CreatingBasicAnimations/CreatingBasicAnimations.html

WWDC
- https://developer.apple.com/videos/play/wwdc2023/10156/ (Explore SwiftUI animation)
- https://developer.apple.com/videos/play/wwdc2023/10158/ (Animate with springs)
- https://developer.apple.com/videos/play/wwdc2023/10055/ (What's new in UIKit)
- https://developer.apple.com/videos/play/wwdc2024/10145/ (Enhance your UI animations and transitions)
- https://developer.apple.com/videos/play/wwdc2024/10144/ (What's new in SwiftUI, bridge at 18:34)
- https://nonstrict.eu/wwdcindex/wwdc2014/236/ (WWDC14 236, transcript, secondary host)
- https://nonstrict.eu/wwdcindex/wwdc2017/230/ (WWDC17 230, transcript, secondary host)

Cross-check only
- https://www.objc.io/blog/2021/11/25/transactions-and-animations/
- https://fatbobman.com/en/posts/mastering-transaction/
- https://blog.overdesigned.net/posts/2021-09-29-swiftui-animation-tricks/
- https://www.hackingwithswift.com/quick-start/swiftui/how-to-animate-changes-in-binding-values
- https://stackoverflow.com/questions/69443588/how-to-replace-deprecated-animation-in-swiftui
- https://wwdcnotes.com/documentation/wwdc14-236-building-interruptible-and-responsive-interactions/
- https://wwdcnotes.com/documentation/wwdc17-230-advanced-animations-with-uikit/

Not used (tried, unavailable): SwiftUI Lab and Swift by Sundell were not needed; objc.io and Fatbobman covered the cross-check.


## iOS 13.0 deployment target

- Build exit noted in log: `EXIT_CODE:` line

### `animation(_:value:)`

    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/Ep01Verify/Sources/Ep01VerifyApp.swift:3:1: error: 'main()' is only available in iOS 14.0 or newer
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/Ep01Verify/Sources/Ep01VerifyApp.swift:4:8: note: add @available attribute to enclosing struct
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/Ep01Verify/Sources/Ep01VerifyApp.swift:5:20: error: 'Scene' is only available in iOS 14.0 or newer
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/Ep01Verify/Sources/Ep01VerifyApp.swift:5:9: note: add @available attribute to enclosing property
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/Ep01Verify/Sources/Ep01VerifyApp.swift:4:8: note: add @available attribute to enclosing struct

### `animation(_:body:)`

    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/Ep01Verify/Sources/Ep01VerifyApp.swift:3:1: error: 'main()' is only available in iOS 14.0 or newer
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/Ep01Verify/Sources/Ep01VerifyApp.swift:4:8: note: add @available attribute to enclosing struct
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/Ep01Verify/Sources/Ep01VerifyApp.swift:5:20: error: 'Scene' is only available in iOS 14.0 or newer
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/Ep01Verify/Sources/Ep01VerifyApp.swift:5:9: note: add @available attribute to enclosing property
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/Ep01Verify/Sources/Ep01VerifyApp.swift:4:8: note: add @available attribute to enclosing struct

## iOS 15.0 deployment target

- Build exit noted in log: `EXIT_CODE:` line

### `animation(_:value:)`

    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:76:12: error: 'animate(springDuration:bounce:initialSpringVelocity:delay:options:animati
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:75:6: note: add @available attribute to enclosing global function
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:122:18: error: 'animation(_:body:)' is only available in iOS 17.0 or newer
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:116:9: note: add @available attribute to enclosing property
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:113:8: note: add @available attribute to enclosing struct
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:155:17: error: 'withAnimation(_:completionCriteria:_:completion:)' is only available in 
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:151:9: note: add @available attribute to enclosing property
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:148:8: note: add @available attribute to enclosing struct
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:163:17: error: 'withAnimation(_:completionCriteria:_:completion:)' is only available in 
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:151:9: note: add @available attribute to enclosing property
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:148:8: note: add @available attribute to enclosing struct
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:235:16: error: 'animate(springDuration:bounce:initialSpringVelocity:delay:options:animat
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:233:10: note: add @available attribute to enclosing instance method
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:199:7: note: add @available attribute to enclosing class
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:245:22: error: 'init(duration:bounce:initialVelocity:)' is only available in iOS 17.0 or

### `animation(_:body:)`

    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:122:18: error: 'animation(_:body:)' is only available in iOS 17.0 or newer
    struct ScopedDot: View {                          // iOS 17 fix: animation(_:body:)

### `spring(duration:bounce:)`

    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:76:12: error: 'animate(springDuration:bounce:initialSpringVelocity:delay:options:animati
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:235:16: error: 'animate(springDuration:bounce:initialSpringVelocity:delay:options:animat

### `withAnimation`

    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:155:17: error: 'withAnimation(_:completionCriteria:_:completion:)' is only available in 
    withAnimation(.smooth) {
    withAnimation(.smooth) {
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:163:17: error: 'withAnimation(_:completionCriteria:_:completion:)' is only available in 
    withAnimation(.smooth, completionCriteria: .removed) {
    withAnimation(.smooth, completionCriteria: .removed) {

### `completion:`

    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:76:12: error: 'animate(springDuration:bounce:initialSpringVelocity:delay:options:animati
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:155:17: error: 'withAnimation(_:completionCriteria:_:completion:)' is only available in 
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:163:17: error: 'withAnimation(_:completionCriteria:_:completion:)' is only available in 
    withAnimation(.smooth, completionCriteria: .removed) {
    withAnimation(.smooth, completionCriteria: .removed) {
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:235:16: error: 'animate(springDuration:bounce:initialSpringVelocity:delay:options:animat

### `springDuration`

    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:76:12: error: 'animate(springDuration:bounce:initialSpringVelocity:delay:options:animati
    /Users/runner/work/swiftui-animations-101-checks/swiftui-animations-101-checks/ep01/snippets/Ep01Snippets.swift:235:16: error: 'animate(springDuration:bounce:initialSpringVelocity:delay:options:animat
    UIView.animate(springDuration: 0.5, bounce: 0.3) {
    UIView.animate(springDuration: 0.5, bounce: 0.3) {

### `UIView.animate`

    UIView.animate(
    UIView.animate(
    UIView.animate(springDuration: 0.5, bounce: 0.3) {
    UIView.animate(springDuration: 0.5, bounce: 0.3) {

### `.bouncy`

    .animation(.bouncy) {
    .animation(.bouncy) {

### `.smooth`

    withAnimation(.smooth) {
    withAnimation(.smooth) {
    withAnimation(.smooth, completionCriteria: .removed) {
    withAnimation(.smooth, completionCriteria: .removed) {

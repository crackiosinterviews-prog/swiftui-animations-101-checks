enum Ep01ShowcaseRegistration {
    static func bootstrap() {
        ShowcaseRegistry.register(Ep01TwoLaneShowcaseScene.self)
        ShowcaseRegistry.register(Ep01GotchaShowcaseScene.self)
        ShowcaseRegistry.register(Ep01UIKitShowcaseScene.self)
        ShowcaseRegistry.register(Ep01ExplicitImplicitShowcaseScene.self)
    }
}
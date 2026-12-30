import Testing
@testable import MasalaMesa

struct TimerNameTests {
    @Test func aTypedNameFitsTheLockScreen() {
        #expect(KitchenTimer.name("  Basmati \n rice ") == "Basmati rice")
        #expect(KitchenTimer.name(" \n") == nil)
        #expect(KitchenTimer.name(String(repeating: "a", count: 90))?.count == 30)
        let family = try? #require(KitchenTimer.name(String(repeating: "👨‍👩‍👧‍👦", count: 40)))
        #expect((1 ... 200).contains(family?.utf8.count ?? 0))
    }
}

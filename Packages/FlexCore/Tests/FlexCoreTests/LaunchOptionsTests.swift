import Testing
@testable import FlexCore

@Test func tabsFollowThePRDOrder() {
    #expect(AppTab.allCases.map(\.rawValue) == ["dash", "workouts", "start", "logs", "music"])
}

@Test func normalLaunchOpensDashWithoutDemoData() {
    let options = LaunchOptions(arguments: ["/path/to/FLEX"])
    #expect(options == LaunchOptions())
    #expect(options.initialTab == .dash)
}

@Test(arguments: AppTab.allCases)
func screenArgumentOpensThatTab(tab: AppTab) {
    let options = LaunchOptions(arguments: ["FLEX", "-FLEXDemo", "YES", "-FLEXScreen", tab.rawValue])
    #expect(options.usesDemoData)
    #expect(options.initialTab == tab)
}

@Test func badArgumentsFallBackToDash() {
    #expect(LaunchOptions(arguments: ["FLEX", "-FLEXScreen"]).initialTab == .dash)
    #expect(LaunchOptions().syncs && !LaunchOptions(arguments: ["FLEX", "-FLEXDemo", "YES"]).syncs)
    #expect(LaunchOptions(arguments: ["FLEX", "-FLEXDemo", "EMPTY", "-FLEXSync", "YES"]).syncs)
    let kept = LaunchOptions(arguments: ["FLEX", "-FLEXDemo", "KEEP"])
    #expect(kept.usesDemoData && kept.demoFile == .keep && LaunchOptions(arguments: ["FLEX", "-FLEXDemo", "YES"]).demoFile == nil)
    #expect(LaunchOptions(arguments: ["FLEX", "-FLEXScreen", "nope"]).initialTab == .dash)
    #expect(LaunchOptions(arguments: ["FLEX", "-FLEXScreen", "-FLEXDemo", "NO"]) == LaunchOptions())
}

@Test func onlyARealStartPlaysTheOpening() {
    #expect(LaunchOptions(arguments: ["FLEX"]).showsIntro)
    #expect(!LaunchOptions(arguments: ["FLEX", "-FLEXDemo", "YES"]).showsIntro && !LaunchOptions(arguments: ["FLEX", "-FLEXWelcome", "restart"]).showsIntro)
    #expect(LaunchOptions(arguments: ["FLEX", "-FLEXDemo", "YES", "-FLEXIntro", "YES"]).showsIntro)
    let held = LaunchOptions(arguments: ["FLEX", "-FLEXDemo", "YES", "-FLEXScreen", "launch"])
    #expect(held.showsIntro && held.holdsIntro)
}

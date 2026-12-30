import Foundation
import Testing
@testable import FlexCore

@Test func touchesWaitUntilTheHintIsGone() {
    let now = Date(timeIntervalSince1970: 1_798_000_000)
    var touches = TouchGuard()
    #expect(!touches.blocks(at: now))
    touches.hold(for: 4, from: now)
    touches.hold(for: 2, from: now + 1) // does not shorten it
    #expect(touches.blocks(at: now + 3.9) && !touches.blocks(at: now + 4))
    touches.cover()
    #expect(touches.blocks(at: now + 600))
    touches.uncover(at: now + 600)
    #expect(touches.blocks(at: now + 600.4) && !touches.blocks(at: now + 600.5))
    touches.uncover(at: now + 700) // it was not covered
    #expect(!touches.blocks(at: now + 700))
}

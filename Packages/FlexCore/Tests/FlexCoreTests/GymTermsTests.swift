import Foundation
import Testing
@testable import FlexCore

@Test func everyKindOfBlockAndSetIsInTheDictionary() {
    let ids = GymTerm.all.map(\.id)
    #expect(Set(ids).count == ids.count)
    for block in BlockType.allCases { #expect(GymTerm.term(for: block) != nil, "\(block)") }
    for set in SetType.allCases { #expect(ids.contains(set.rawValue), "\(set)") }
    for group in GymTerm.Group.allCases { #expect(!GymTerm.terms(in: group).isEmpty, "\(group)") }
}

@Test func termsAreShortAndComplete() {
    for term in GymTerm.all {
        #expect((2...5).contains(term.short.count), "\(term.name) must fit its tile")
        #expect(term.summary.count <= 50 && !term.summary.hasSuffix("."), "\(term.name)")
        #expect(term.details.hasSuffix(".") && !term.points.isEmpty, "\(term.name)")
    }
}

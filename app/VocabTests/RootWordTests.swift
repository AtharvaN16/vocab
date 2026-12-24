import Foundation
import Testing
@testable import Vocab

@Suite struct RootWordTests {
    func root(_ definition: String, _ headword: String) -> String? {
        RootWord.find(in: definition, headword: headword).map { String(definition[$0]) }
    }

    @Test func findsTheRootWhenTheMeaningIsOnlyTheRoot() {
        #expect(root("Consisting of loam; partaking of the nature of loam; resembling loam.", "loamy") == "loam")
        #expect(root("The quality of being sanguine.", "sanguinity") == "sanguine")
        #expect(root("Garrulous talk.", "garrulity") == "Garrulous")
        #expect(root("Something that is ephemeral.", "ephemerality") == "ephemeral")
        #expect(root("Full of, or edged with, reeds.", "reedy") == "reeds")
        #expect(root("The property of being lucid; lucidness.", "lucidity") == "lucid")
    }

    @Test func leavesMeaningsThatExplainThemselves() {
        #expect(root("Talkativeness; the quality of being loquacious.", "loquacity") == nil)
        #expect(root("Covered in mist; foggy.", "misty") == nil)
        #expect(root("Tough; having strong sinews.", "sinewy") == nil)
        #expect(root("Optimism.", "sanguinity") == nil)
    }

    @Test func leavesUnrelatedWordsAlone() {
        #expect(root("Using few words; brief and to the point.", "laconic") == nil)
        #expect(root("Clear, transparent or bright.", "limpid") == nil)
        #expect(root("Relating to the forest; wooded.", "sylvan") == nil)
        #expect(root("Of a word: open to the air.", "open") == nil)
    }

    @Test func skipsShortAndMultiWordHeadwords() {
        #expect(root("Like a cat.", "cat") == nil)
        #expect(root("In the manner of a pear.", "pear tree") == nil)
    }

    @Test func urlRoundTrips() throws {
        let url = try #require(RootWord.url(for: "loam"))
        #expect(RootWord.word(from: url) == "loam")
        #expect(RootWord.word(from: URL(string: "https://example.com")!) == nil)
    }
}

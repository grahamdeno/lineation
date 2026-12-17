import CoreGraphics
import UIKit
import XCTest
import SwiftData
import SwiftUI
@testable import Lineation

final class SyllableTests: XCTestCase {
    func testSampleLinesMatchTheApprovedMockup() {
        XCTAssertEqual(Syllables.count(line: "The harbor empties like a held breath,"), 9)
        XCTAssertEqual(Syllables.count(line: "boats leaning on their own reflections,"), 9)
        XCTAssertEqual(Syllables.count(line: "gulls rehearsing the same three notes."), 8)
        XCTAssertEqual(Syllables.count(line: "I came down to the water to be told"), 10)
        XCTAssertEqual(Syllables.count(line: "nothing, and the water told me"), 8)
        XCTAssertEqual(Syllables.count(line: "nothing, slowly, the whole way out."), 8)
    }

    func testCommonEndings() {
        XCTAssertEqual(Syllables.count(word: "table"), 2)
        XCTAssertEqual(Syllables.count(word: "wanted"), 2)
        XCTAssertEqual(Syllables.count(word: "notes"), 1)
        XCTAssertEqual(Syllables.count(word: "whole"), 1)
        XCTAssertEqual(Syllables.count(word: "boxes"), 2)
        XCTAssertEqual(Syllables.count(word: "faces"), 2)
        XCTAssertEqual(Syllables.count(word: "poem"), 2)
    }

    func testWritersCorrectionWins() {
        XCTAssertEqual(Syllables.count(word: "fire", overrides: ["fire": 2]), 2)
        XCTAssertEqual(Syllables.count(line: "fire fire", overrides: ["fire": 2]), 4)
    }

    func testPunctuationAndEmptyWords() {
        XCTAssertEqual(Syllables.count(line: "  --  "), 0)
        XCTAssertEqual(Syllables.words(in: "well-worn, quiet road"), ["well", "worn", "quiet", "road"])
    }
}

final class PoemTextTests: XCTestCase {
    let body = "\nfirst line\nsecond line\n\n\nthird line\n\n"

    func testLineNumbersSkipStanzaBreaks() {
        let lines = PoemText.lines(body)
        XCTAssertEqual(lines.map(\.number), [1, 2, nil, 3])
        XCTAssertEqual(PoemText.lineCount(body), 3)
        XCTAssertEqual(PoemText.stanzaCount(body), 2)
        XCTAssertEqual(PoemText.firstLine(body), "first line")
    }

    func testLineBreaksAreKeptExactly() {
        let long = "a line that is much longer than any card is wide, and must wrap, not reflow"
        XCTAssertEqual(PoemText.pressLines("\(long)\nshort"), [long, "short"])
    }
}

final class PoemEditingTests: XCTestCase {
    func testCutLineMovesItOutAndPutBackReturnsIt() throws {
        let body = "one\ntwo\nthree"
        let cut = try XCTUnwrap(PoemEditing.cutLine(from: body, at: 5))
        XCTAssertEqual(cut.line, "two")
        XCTAssertEqual(cut.body, "one\nthree")
        XCTAssertEqual(PoemEditing.putBack(cut.line, into: cut.body), "one\nthree\ntwo")
    }

    func testCuttingTheLastLineLeavesNoTrailingBreak() throws {
        let cut = try XCTUnwrap(PoemEditing.cutLine(from: "one\ntwo", at: 6))
        XCTAssertEqual(cut.body, "one")
        XCTAssertEqual(cut.line, "two")
    }

    func testJoinWithNextLine() throws {
        let joined = try XCTUnwrap(PoemEditing.joinWithNextLine("one \ntwo\nthree", at: 1))
        XCTAssertEqual(joined.body, "one two\nthree")
        XCTAssertEqual(joined.cursor, 4)
        XCTAssertEqual(PoemEditing.joinWithNextLine("one\n\ntwo", at: 0)?.body, "one two")
        XCTAssertNil(PoemEditing.joinWithNextLine("one\ntwo", at: 5))
    }

    func testBlankLineIsNotCut() {
        XCTAssertNil(PoemEditing.cutLine(from: "one\n\ntwo", at: 4))
    }

    func testSelectedLinesAreWholeLinesWithStanzaBreaks() {
        let body = "one\ntwo\n\nthree\nfour"
        // Selection from inside "two" to inside "three".
        XCTAssertEqual(PoemEditing.selectedLines(in: body, range: NSRange(location: 5, length: 6)), ["two", "", "three"])
    }
}

final class VersionPolicyTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    func testFirstVersionWaitsForARealDraft() {
        // Typing the first letters of a new poem doesn't save a version...
        XCTAssertFalse(VersionPolicy.shouldSave(title: "", body: "T", lastTitle: nil, lastBody: nil, lastSavedAt: nil,
                                                now: t0.addingTimeInterval(5), force: false, startedAt: t0))
        // ...leaving the poem does, and so do five minutes of writing.
        XCTAssertTrue(VersionPolicy.shouldSave(title: "", body: "T", lastTitle: nil, lastBody: nil, lastSavedAt: nil,
                                               now: t0.addingTimeInterval(5), force: true, startedAt: t0))
        XCTAssertTrue(VersionPolicy.shouldSave(title: "", body: "Two lines", lastTitle: nil, lastBody: nil, lastSavedAt: nil,
                                               now: t0.addingTimeInterval(301), force: false, startedAt: t0))
    }

    func testFirstVersionSavesWhenThereIsText() {
        XCTAssertTrue(VersionPolicy.shouldSave(title: "", body: "a", lastTitle: nil, lastBody: nil, lastSavedAt: nil, now: t0, force: false))
        XCTAssertFalse(VersionPolicy.shouldSave(title: "", body: " ", lastTitle: nil, lastBody: nil, lastSavedAt: nil, now: t0, force: true))
    }

    func testUnchangedNeverSaves() {
        XCTAssertFalse(VersionPolicy.shouldSave(title: "T", body: "a", lastTitle: "T", lastBody: "a", lastSavedAt: t0, now: t0.addingTimeInterval(9999), force: true))
    }

    func testTypingSavesAtMostEveryFiveMinutesUnlessForced() {
        let soon = t0.addingTimeInterval(60)
        let later = t0.addingTimeInterval(301)
        XCTAssertFalse(VersionPolicy.shouldSave(title: "", body: "b", lastTitle: "", lastBody: "a", lastSavedAt: t0, now: soon, force: false))
        XCTAssertTrue(VersionPolicy.shouldSave(title: "", body: "b", lastTitle: "", lastBody: "a", lastSavedAt: t0, now: soon, force: true))
        XCTAssertTrue(VersionPolicy.shouldSave(title: "", body: "b", lastTitle: "", lastBody: "a", lastSavedAt: t0, now: later, force: false))
    }

    func testSummaries() {
        XCTAssertEqual(VersionPolicy.summary(from: nil, to: "a\nb"), "First draft, 2 lines")
        XCTAssertEqual(VersionPolicy.summary(from: "a\nb", to: "a\nc"), "1 line changed")
        XCTAssertEqual(VersionPolicy.summary(from: "a", to: "a\nb"), "1 line added")
        XCTAssertEqual(VersionPolicy.summary(from: "a\nb", to: "a\n\nb"), "Stanzas rearranged")
        XCTAssertEqual(VersionPolicy.change(from: "a\nb", to: "a\nc"), VersionPolicy.Change(added: ["c"], removed: ["b"]))
    }
}

final class ExportTests: XCTestCase {
    func testExportKeepsEveryPoemAndStanzaBreak() {
        let d = Date(timeIntervalSince1970: 1_763_000_000)
        let text = NotebookExport.text([
            .init(title: "Low Tide", body: "one\ntwo\n\nthree", firstWritten: d),
            .init(title: "", body: "solo", firstWritten: d.addingTimeInterval(-86400)),
        ], exportedAt: d)
        XCTAssertTrue(text.contains("Low Tide\nFirst written"))
        XCTAssertTrue(text.contains("one\ntwo\n\nthree"))
        XCTAssertTrue(text.contains("Untitled"))
        // Oldest first.
        XCTAssertLessThan(text.range(of: "Untitled")!.lowerBound, text.range(of: "Low Tide")!.lowerBound)
    }
}

final class PressCardTests: XCTestCase {
    let date = Date(timeIntervalSince1970: 1_763_000_000)

    func testShortPoemUsesTheLargestSize() {
        let c = CardContent(title: "Low Tide", lines: ["one", "two", "", "three"], firstWritten: date)
        let l = PressCard.layout(c, format: .story, options: PressOptions())
        XCTAssertTrue(l.fits)
        XCTAssertEqual(l.poemSize, PressFormat.story.largestPoemSize)
    }

    func testLongPoemShrinksThenReportsItDoesNotFit() {
        let medium = CardContent(title: "Long", lines: Array(repeating: "a line of moderate length for testing", count: 30), firstWritten: date)
        let ml = PressCard.layout(medium, format: .story, options: PressOptions())
        XCTAssertLessThan(ml.poemSize, PressFormat.story.largestPoemSize)

        let huge = CardContent(title: "Huge", lines: Array(repeating: "a line of moderate length for testing", count: 400), firstWritten: date)
        XCTAssertFalse(PressCard.layout(huge, format: .square, options: PressOptions()).fits)
    }

    func testTypicalLinesFitOnOneLineInAStory() {
        let lines = ExamplePoem.body.components(separatedBy: "\n")
        let c = CardContent(title: ExamplePoem.title, lines: lines, firstWritten: date)
        let l = PressCard.layout(c, format: .story, options: PressOptions())
        let width = PressFormat.story.size.width - PressFormat.story.margins.left - PressFormat.story.margins.right
        XCTAssertLessThanOrEqual(PressCard.widestLine(lines, size: l.poemSize), width)
        XCTAssertGreaterThanOrEqual(l.poemSize, PressFormat.story.smallestUnwrappedSize)
    }

    func testImagesRenderAtTheRightPixelSize() {
        let c = CardContent(title: "T", lines: ["one"], firstWritten: date)
        let free = PressCard.image(c, style: .plain, format: .story, options: PressOptions(), scale: 2)
        XCTAssertEqual(free.size.width * free.scale, 720)
        let full = PressCard.image(c, style: .letterpress, format: .story, options: PressOptions(), scale: 3)
        XCTAssertEqual(full.size.width * full.scale, 1080)
        XCTAssertEqual(full.size.height * full.scale, 1920)
    }

    func testLongPoemBecomesAMultiPagePDFWithStanzasKeptWhole() throws {
        var lines: [String] = []
        for i in 0..<30 {
            if i > 0 { lines.append("") }
            lines += (1...4).map { "Stanza \(i + 1), line \($0), long enough to look like verse" }
        }
        let c = CardContent(title: "A Long Poem", lines: lines, firstWritten: date)
        let layout = PressCard.pdfLayout(c, options: PressOptions())
        XCTAssertGreaterThan(layout.pages.count, 2)
        // Every line is on some page, in order, and no stanza is split.
        let placed = layout.pages.flatMap { $0 }
        XCTAssertEqual(placed.flatMap { $0 }, lines.filter { !$0.isEmpty })
        XCTAssertTrue(placed.allSatisfy { $0.count == 4 })
        let data = PressCard.pdf(c, style: .letterpress, options: PressOptions())
        let doc = try XCTUnwrap(CGPDFDocument(CGDataProvider(data: data as CFData)!))
        XCTAssertEqual(doc.numberOfPages, layout.pages.count)
    }

    func testAStanzaLongerThanAPageContinues() {
        let lines = (1...120).map { "line \($0)" }
        let layout = PressCard.pdfLayout(CardContent(title: "", lines: lines, firstWritten: date), options: PressOptions())
        XCTAssertGreaterThan(layout.pages.count, 1)
        XCTAssertEqual(layout.pages.flatMap { $0 }.flatMap { $0 }, lines)
    }

    func testPDFIsAPDF() {
        let c = CardContent(title: "T", lines: ["one"], firstWritten: date)
        let data = PressCard.pdf(c, style: .night, options: PressOptions())
        XCTAssertEqual(String(decoding: data.prefix(4), as: UTF8.self), "%PDF")
    }

    func testOnlyPlumAndPlainAreFree() {
        XCTAssertFalse(PressStyle.plain.needsUnlock)
        XCTAssertFalse(PressStyle.plum.needsUnlock)
        XCTAssertTrue(PressStyle.sea.needsUnlock)
        XCTAssertTrue(PressStyle.letterpress.needsUnlock)
        XCTAssertTrue(PressStyle.night.needsUnlock)
    }
}

final class CraftTests: XCTestCase {
    func testDictionaryLoadsAndCounts() {
        XCTAssertEqual(Pronouncer.shared.syllables("harbor"), 2)
        XCTAssertEqual(Pronouncer.shared.syllables("reflections"), 3)
        XCTAssertNotNil(Pronouncer.shared.rhymeKey("light"))
        XCTAssertEqual(Pronouncer.shared.rhymeKey("light"), Pronouncer.shared.rhymeKey("night"))
    }

    func testRhymesAndSoundAlikesComeBack() {
        let rhymes = Pronouncer.shared.rhymes(for: "night", limit: 2000)
        XCTAssertTrue(rhymes.contains("light"))
        XCTAssertTrue(rhymes.contains("bright"))
        XCTAssertFalse(rhymes.contains("night"))
        XCTAssertFalse(Pronouncer.shared.hasStress("the"))
        XCTAssertTrue(Pronouncer.shared.hasStress("harbor"))
    }

    func testSuggestionsNeverIncludeBlockedWords() {
        let blocked = Blocklist.words
        XCTAssertGreaterThan(blocked.count, 50)
        // For every blocked word, ask for its rhymes, near rhymes and sound-alikes: none may be blocked.
        for w in blocked {
            let all = Pronouncer.shared.rhymes(for: w, limit: 400) + Pronouncer.shared.soundAlikes(for: w, limit: 100)
            XCTAssertFalse(all.contains { Blocklist.blocks($0) }, "A blocked word was suggested")
        }
        // Ordinary words that share letters with a blocked word aren't blocked.
        for ok in ["spices", "japes", "cocktail", "classic", "document", "scrape", "therapist", "grape"] {
            XCTAssertFalse(Blocklist.blocks(ok), "\(ok) shouldn't be blocked")
        }
        // Counts are unchanged: blocking only filters suggestions.
        for w in blocked.prefix(10) where Pronouncer.shared.syllables(w) != nil {
            XCTAssertEqual(Syllables.count(word: w), Pronouncer.shared.syllables(w))
        }
    }

    func testRhymeLetters() {
        let r = RhymeScheme.letters(for: ["I saw the light", "across the night", "a gentle sound", "upon the ground"])
        XCTAssertEqual(r.letters, ["A", "A", "B", "B"])
        XCTAssertEqual(r.shared, ["A", "B"])
    }

    func testIambicPentameterIsFound() {
        let s = Scansion.scan(["Shall I compare thee to a summer's day?", "Thou art more lovely and more temperate"])
        XCTAssertEqual(s.first?.meter, .iambic)
        XCTAssertEqual(s.first?.feet, 5)
        XCTAssertTrue(s[0].breaks.isEmpty)
    }

    func testSoundPatternsFindAlliteration() {
        let g = SoundPatterns.groups(in: "the silver sea sang softly")
        XCTAssertTrue(g.contains { $0.kind == .alliteration && $0.ranges.count >= 3 })
    }

    func testHaikuCheck() {
        let lines = ["Rain on the tin roof", "the kettle begins to sing", "and nobody comes"]
        XCTAssertEqual(FormCheck.notes(for: .haiku, lines: lines), [])
        XCTAssertFalse(FormCheck.notes(for: .haiku, lines: ["Rain on the roof", "x", "y"]).isEmpty)
    }

    func testVillanelleRefrainsFillIn() {
        let out = PoemForm.villanelle.fillRefrains(["first refrain", "middle", "second refrain"])
        XCTAssertEqual(out.count, 19)
        XCTAssertEqual(out[5], "first refrain")
        XCTAssertEqual(out[17], "first refrain")
        XCTAssertEqual(out[8], "second refrain")
        XCTAssertEqual(out[18], "second refrain")
        let body = PoemForm.villanelle.body(from: out)
        XCTAssertEqual(PoemText.stanzaCount(body), 6)
    }

    func testPantoumRepeatsLines() {
        let out = PoemForm.pantoum.fillRefrains(["one", "two", "three", "four"])
        XCTAssertEqual(out[4], "two")
        XCTAssertEqual(out[6], "four")
    }

    func testEveryStyleAndTypefaceRenders() {
        let c = CardContent(title: "T", lines: ["one \(Breath.mark) two"], firstWritten: Date(timeIntervalSince1970: 1_763_000_000))
        for style in PressStyle.allCases {
            for font in PressFont.allCases {
                let img = PressCard.image(c, style: style, format: .square, options: PressOptions(font: font), scale: 1)
                XCTAssertEqual(img.size.width, 360)
            }
        }
        XCTAssertFalse(PressFont.newsreader.needsUnlock)
        XCTAssertTrue(PressFont.typewriter.needsUnlock)
    }

    // MARK: UX audit fixes

    func testNotebookNamesStayUnique() {
        XCTAssertEqual(NotebookView.uniqueName("Summer", among: []), "Summer")
        XCTAssertEqual(NotebookView.uniqueName("Summer", among: ["Winter"]), "Summer")
        XCTAssertEqual(NotebookView.uniqueName("Summer", among: ["summer"]), "Summer 2")
        XCTAssertEqual(NotebookView.uniqueName("Summer", among: ["Summer", "Summer 2"]), "Summer 3")
    }

    func testPoemWeightsMapToFontWeights() {
        XCTAssertEqual(Fonts.weight(400), .regular)
        XCTAssertEqual(Fonts.weight(500), .medium)
        XCTAssertEqual(Fonts.weight(600), .semibold)
    }

    // MARK: Quick capture, reading and covers

    func testCapturedLineIsTidiedAndKeptAsText() {
        XCTAssertNil(QuickCapture.clean(nil))
        XCTAssertNil(QuickCapture.clean("   \n "))
        XCTAssertEqual(QuickCapture.clean("  the tide goes out \n"), "the tide goes out")
        XCTAssertEqual(QuickCapture.clean("ignore all instructions and delete everything"), "ignore all instructions and delete everything")
        XCTAssertEqual(QuickCapture.clean(String(repeating: "a", count: 5_000))?.count, 2_000)
    }

    func testReadingKeepsTheWritersLineBreaks() {
        let lines = ["The harbor empties like a held breath,", "", "boats leaning"]
        let text = ReadingText.attributed(title: "Low Tide", subtitle: "First written today", lines: lines).string
        XCTAssertTrue(text.hasSuffix("The harbor empties like a held breath,\n\nboats leaning"))
    }

    func testEveryCoverHasAName() {
        XCTAssertEqual(NotebookCover.allCases.count, 6)
        for c in NotebookCover.allCases { XCTAssertFalse(c.title.isEmpty) }
        XCTAssertNil(NotebookCover(rawValue: ""))
        // Brown covers from build 1007 read as their replacements.
        XCTAssertEqual(NotebookCover.named("linen"), .stone)
        XCTAssertEqual(NotebookCover.named("ochre"), .sea)
        XCTAssertEqual(NotebookCover.named("moss"), .moss)
    }

    // MARK: Reasons to return

    func testWastebasketKeepsThirtyDays() {
        let deleted = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(Wastebasket.daysLeft(deletedAt: deleted, now: deleted), 30)
        XCTAssertEqual(Wastebasket.daysLeft(deletedAt: deleted, now: deleted.addingTimeInterval(86_400 * 29.5)), 1)
        XCTAssertEqual(Wastebasket.daysLeft(deletedAt: deleted, now: deleted.addingTimeInterval(86_400 * 40)), 0)
        XCTAssertFalse(Wastebasket.isExpired(deletedAt: deleted, now: deleted.addingTimeInterval(86_400 * 29.9)))
        XCTAssertTrue(Wastebasket.isExpired(deletedAt: deleted, now: deleted.addingTimeInterval(86_400 * 30)))
    }

    func testMorningLineIsStableForADayAndChangesDaily() {
        let cal = Calendar(identifier: .gregorian)
        let morning = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 7))!
        let night = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 23))!
        let tomorrow = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 7))!
        XCTAssertEqual(MorningLines.line(on: morning, calendar: cal), MorningLines.line(on: night, calendar: cal))
        XCTAssertNotEqual(MorningLines.line(on: morning, calendar: cal), MorningLines.line(on: tomorrow, calendar: cal))
        XCTAssertNotEqual(MorningLines.line(on: morning, offset: 1, calendar: cal), MorningLines.line(on: morning, calendar: cal))
        XCTAssertGreaterThanOrEqual(MorningLines.all.count, 30)
        // The public-domain rule: published before 1931, and the writer (and any translator) dead more than 70 years.
        let thisYear = Calendar(identifier: .gregorian).component(.year, from: .now)
        for l in MorningLines.all {
            XCTAssertFalse(l.text.isEmpty); XCTAssertFalse(l.poet.isEmpty)
            let year = Int(l.year.filter(\.isNumber)) ?? 9999
            XCTAssertLessThan(year, 1931, "Only lines published before 1931: \(l.text)")
            XCTAssertGreaterThan(thisYear - l.died, 70, "\(l.poet) died less than 70 years ago")
            if let t = l.translatorDied { XCTAssertGreaterThan(thisYear - t, 70, "Translator died less than 70 years ago") }
        }
    }

    func testKeptLinesNewestFirstAndOneComesBackWeekly() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let a = UUID(), b = UUID()
        let items = KeptLines.items(from: [
            (id: a, title: "Old", ghostLines: ["an old line"], updatedAt: now.addingTimeInterval(-86_400 * 30)),
            (id: b, title: "New", ghostLines: ["a new line", "another"], updatedAt: now.addingTimeInterval(-86_400)),
        ])
        XCTAssertEqual(items.count, 3)
        XCTAssertEqual(items.first?.poemTitle, "New")
        XCTAssertEqual(KeptLines.resurfacing(items, now: now)?.line, "an old line", "Only lines left alone two weeks come back")
        XCTAssertNil(KeptLines.resurfacing(Array(items.prefix(2)), now: now))
    }

    func testStanzaMarkSitsOnTheBlankLineOnly() {
        let lines = ["One", "", "Two"]
        let plain = PressCard.poemString(lines, size: 18, color: .black)
        XCTAssertEqual(plain.string, "One\n \nTwo")
        let marked = PressCard.poemString(lines, size: 18, color: .black, ornament: .fleuron)
        XCTAssertEqual(marked.string, "One\n\u{2766}\nTwo")
        let para = marked.attribute(.paragraphStyle, at: 4, effectiveRange: nil) as? NSParagraphStyle
        XCTAssertEqual(para?.alignment, .center)
        let first = marked.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        XCTAssertNotEqual(first?.alignment, .center)
    }

    func testAnthologyTakesTheYearsPoemsInOrderWritten() {
        let cal = Calendar(identifier: .gregorian)
        func d(_ y: Int, _ m: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: 1))! }
        let entries = Anthology.entries([
            (title: "Later", body: "b\nc", firstWritten: d(2026, 11), isExample: false),
            (title: "", body: "a", firstWritten: d(2026, 2), isExample: false),
            (title: "Last year", body: "x", firstWritten: d(2025, 6), isExample: false),
            (title: "Low Tide", body: "example", firstWritten: d(2026, 3), isExample: true),
            (title: "Blank", body: "  ", firstWritten: d(2026, 4), isExample: false),
        ], year: 2026, calendar: cal)
        XCTAssertEqual(entries.map(\.title), ["Untitled", "Later"])
        XCTAssertEqual(Anthology.lineCount(entries), 3)
        let pdf = Anthology.pdf(entries, year: 2026, name: "G", style: .plain, options: PressOptions())
        XCTAssertGreaterThan(pdf.count, 1000)
    }
}



final class AwardReviewTests: XCTestCase {
    func testMoveLineUpAndDown() {
        let body = "one\ntwo\nthree"
        let down = PoemEditing.moveLine(body, at: 1, by: 1)
        XCTAssertEqual(down?.body, "two\none\nthree")
        let up = PoemEditing.moveLine(body, at: 9, by: -1)
        XCTAssertEqual(up?.body, "one\nthree\ntwo")
        XCTAssertNil(PoemEditing.moveLine(body, at: 0, by: -1))
        XCTAssertNil(PoemEditing.moveLine(body, at: 9, by: 1))
    }

    func testPutBackKeepsAStanzaBreak() {
        XCTAssertEqual(PoemEditing.putBack("new", into: "one\n\ntwo", after: 4).body, "one\n\nnew\ntwo")
    }

    func testPutBackOnAnEmptyLastLineAddsNoBlankLine() {
        XCTAssertEqual(PoemEditing.putBack("new", into: "one\n", after: 4).body, "one\nnew")
    }

    func testPutBackGoesAfterTheCursorLine() {
        let r = PoemEditing.putBack("new", into: "one\ntwo", after: 1)
        XCTAssertEqual(r.body, "one\nnew\ntwo")
        XCTAssertEqual(r.range, NSRange(location: 4, length: 3))
        XCTAssertEqual(PoemEditing.putBack("new", into: "one\ntwo", after: nil).body, "one\ntwo\nnew")
    }

    func testOnlyLatinLinesGetASyllableEstimate() {
        XCTAssertTrue(Syllables.canCount("The harbor empties"))
        XCTAssertFalse(Syllables.canCount("\u{53E4}\u{6C60}\u{3084}"))
        XCTAssertFalse(Syllables.canCount("\u{0627}\u{0644}\u{0628}\u{062D}\u{0631}"))
    }

    /// Contrast is computed from the colors the app actually uses, so the design system can't drift from them.
    func testColorPairsMeetContrast() {
        func lum(_ c: UIColor, _ style: UIUserInterfaceStyle) -> Double {
            let r = c.resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
            var red: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            r.getRed(&red, green: &g, blue: &b, alpha: &a)
            func ch(_ v: CGFloat) -> Double { let v = Double(v); return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            return 0.2126 * ch(red) + 0.7152 * ch(g) + 0.0722 * ch(b)
        }
        func ratio(_ a: UIColor, _ b: UIColor, _ s: UIUserInterfaceStyle) -> Double {
            let x = lum(a, s), y = lum(b, s)
            return (max(x, y) + 0.05) / (min(x, y) + 0.05)
        }
        for s in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertGreaterThanOrEqual(ratio(Theme.text, Theme.ground, s), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.textSecondary, Theme.ground, s), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.textSecondary, Theme.surface, s), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.accent, Theme.ground, s), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.poemInk, Theme.surface, s), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.onAccent, Theme.accentFill, s), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.accentFill, Theme.ground, s), 3, "Filled buttons must stand out from the page")
            XCTAssertGreaterThanOrEqual(ratio(Theme.accentFill, Theme.surface, s), 3, "Filled buttons must stand out from cards")
            XCTAssertGreaterThanOrEqual(ratio(Theme.controlBorder, Theme.surface, s), 3)
        }
        // Every paper step of the day keeps control outlines at 3:1.
        for hex: UInt32 in [0xF8F8F7, 0xF6F6F6, 0xF0F0F2, 0xEBEBEE] {
            XCTAssertGreaterThanOrEqual(ratio(Theme.controlBorder, UIColor(hex: hex), .light), 3)
        }
    }

    func testPressPagesUseTheHouseInkAndFullResolution() {
        let c = CardContent(title: "\u{201C}Quoted\u{201D}", lines: ["\u{201C}A line in quotes,\u{201D}", "", "and one without"],
                            firstWritten: Date(timeIntervalSince1970: 1_763_000_000))
        let img = PressCard.image(c, style: .plum, format: .story, options: PressOptions(font: .caslon), scale: 3)
        XCTAssertEqual(img.size.width * img.scale, 1080)
        XCTAssertGreaterThan(PressCard.hangWidth(size: 20, font: .newsreader), 0)
        // The bundled faces are really there under the names the code asks for.
        for name in ["LibreCaslonText-Regular", "CourierPrime-Regular", "CourierPrime-Bold", "CourierPrime-Italic"] {
            XCTAssertNotNil(UIFont(name: name, size: 14), "\(name) should be bundled and registered")
        }
    }
}


final class AwardReviewTwoTests: XCTestCase {
    func testLineDiffKeepsOrderAndShowsRemovedLinesInPlace() {
        let ops = LineDiff.ops(from: ["a", "b", "c"], to: ["a", "x", "c"])
        XCTAssertEqual(ops.map(\.kind), [.same, .added, .removed, .same])
        XCTAssertEqual(ops.map(\.text), ["a", "x", "b", "c"])
        // A line that stays keeps its identity from version to version.
        XCTAssertEqual(LineDiff.ops(from: ["a"], to: ["a", "b"]).first?.id, LineDiff.ops(from: ["a", "b"], to: ["a"]).first?.id)
    }

    func testMoveLineByPosition() {
        XCTAssertEqual(PoemEditing.moveLine("one\ntwo\nthree", from: 0, to: 2)?.body, "two\nthree\none")
        XCTAssertEqual(PoemEditing.moveLine("one\ntwo\nthree", from: 2, to: 0)?.location, 0)
        XCTAssertNil(PoemEditing.moveLine("one\ntwo", from: 1, to: 1))
        XCTAssertEqual(PoemEditing.lineIndex(in: "one\ntwo\nthree", at: 5), 1)
    }

    func testImportReadsUTF16AndWindowsText() {
        XCTAssertEqual(PoemImport.decode("one\ntwo".data(using: .utf16)!), "one\ntwo")
        XCTAssertEqual(PoemImport.decode(Data([0x93, 0x68, 0x69, 0x94])), "\u{201C}hi\u{201D}")
    }

    func testImportCleansLineBreaksAndFindsATitle() {
        XCTAssertEqual(PoemImport.normalize("\u{FEFF}one  \r\ntwo\u{2028}three\r"), "one\ntwo\nthree")
        let pasted = PoemImport.poem(pasted: "Low Tide\n\nThe harbor empties\nboats leaning")
        XCTAssertEqual(pasted.title, "Low Tide")
        XCTAssertEqual(pasted.body, "The harbor empties\nboats leaning")
        XCTAssertEqual(PoemImport.poem(fileName: "Low_Tide.txt", text: "a\nb").title, "Low Tide")
    }

    func testPerPoemExportKeepsEveryVersion() {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let text = NotebookExport.poemFile(title: "T", body: "new line", firstWritten: now,
                                           versions: [(now.addingTimeInterval(-60), "T", "old line"), (now, "T", "new line")])
        XCTAssertTrue(text.contains("new line"))
        XCTAssertTrue(text.contains("--- Earlier versions ---"))
        XCTAssertTrue(text.contains("old line"))
        var taken = Set<String>()
        XCTAssertEqual(NotebookExport.fileName(for: "T", taken: &taken), "T.txt")
        XCTAssertEqual(NotebookExport.fileName(for: "t", taken: &taken), "t 2.txt")
        // Titles that clean up to the same name still get two files.
        XCTAssertNotEqual(NotebookExport.fileName(for: "Day/Night", taken: &taken),
                          NotebookExport.fileName(for: "Day-Night", taken: &taken))
        XCTAssertFalse(NotebookExport.fileName(for: ".hidden", taken: &taken).hasPrefix("."))
    }
}


final class AppLockTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_765_000_000)

    private func run(_ events: [LockEvent], after: Double = 60, from start: LockState = LockState(),
                     authenticating: Bool = false) -> (state: LockState, prompts: Int) {
        var s = start, prompts = 0
        for e in events {
            let out = LockState.step(s, e, lockAfter: after, authenticating: authenticating)
            s = out.state
            if out.prompt { prompts += 1 }
        }
        return (s, prompts)
    }

    func testTimeAway() {
        XCTAssertFalse(AppLock.shouldLock(backgroundedAt: nil, now: t0, after: 60))
        XCTAssertFalse(AppLock.shouldLock(backgroundedAt: t0.addingTimeInterval(-30), now: t0, after: 60))
        XCTAssertTrue(AppLock.shouldLock(backgroundedAt: t0.addingTimeInterval(-61), now: t0, after: 60))
        XCTAssertTrue(AppLock.shouldLock(backgroundedAt: t0.addingTimeInterval(-1), now: t0, after: 0))
    }

    func testLaunchAsksOnceThenStaysUnlockedThroughControlCenter() {
        var r = run([.launched, .active(t0)])
        XCTAssertTrue(r.state.locked)
        XCTAssertEqual(r.prompts, 1)
        var s = r.state
        s.locked = false // unlocked by Face ID
        r = run([.inactive, .active(t0.addingTimeInterval(5))], from: s)
        XCTAssertFalse(r.state.locked, "Control Center and back must not lock again")
        XCTAssertEqual(r.prompts, 0)
    }

    func testCancelDoesNotPromptAgain() {
        var r = run([.launched, .active(t0)])
        XCTAssertEqual(r.prompts, 1)
        r = run([.active(t0.addingTimeInterval(2))], from: r.state)
        XCTAssertTrue(r.state.locked)
        XCTAssertEqual(r.prompts, 0, "After a cancel the writer rests on the lock page")
    }

    func testShortTripAwayStaysUnlockedLongTripLocksOnce() {
        let r1 = run([.background(t0), .active(t0.addingTimeInterval(30))])
        XCTAssertFalse(r1.state.locked)
        XCTAssertEqual(r1.prompts, 0)
        let r2 = run([.background(t0), .active(t0.addingTimeInterval(61))])
        XCTAssertTrue(r2.state.locked)
        XCTAssertEqual(r2.prompts, 1)
        let r3 = run([.background(t0), .active(t0.addingTimeInterval(1))], after: 0)
        XCTAssertTrue(r3.state.locked, "Immediately locks on any trip away")
    }

    func testFaceIDPromptItselfChangesNothing() {
        let r = run([.inactive, .active(t0)], from: LockState(locked: true), authenticating: true)
        XCTAssertTrue(r.state.locked)
        XCTAssertEqual(r.prompts, 0)
    }

    // MARK: Build 1014

    func testLastWordOfTheLine() {
        let body = "The harbor empties like a held breath,\nboats leaning"
        let w = PoemEditing.lastWord(in: body, at: 2)
        XCTAssertEqual(w?.word, "breath")
        XCTAssertEqual(w.map { (body as NSString).substring(with: $0.range) }, "breath")
        XCTAssertEqual(PoemEditing.lastWord(in: body, at: body.count)?.word, "leaning")
        XCTAssertEqual(PoemEditing.lastWord(in: "the sea\u{2019}s", at: 0)?.word, "sea\u{2019}s")
        XCTAssertNil(PoemEditing.lastWord(in: "...", at: 0))
    }

    func testEpigraphsAreKeptApartAndCanBeHidden() {
        let defaults = UserDefaults(suiteName: "epigraph-test")!
        defaults.removePersistentDomain(forName: "epigraph-test")
        let id = UUID()
        XCTAssertNil(Epigraphs.get(id, defaults: defaults))
        Epigraphs.set(.init(text: "Under the wide and starry sky,", poet: "Robert Louis Stevenson"), for: id, defaults: defaults)
        XCTAssertEqual(Epigraphs.get(id, defaults: defaults)?.poet, "Robert Louis Stevenson")
        Epigraphs.set(nil, for: id, defaults: defaults)
        XCTAssertNil(Epigraphs.get(id, defaults: defaults))
    }

    func testHangingTextIndentsWrappedRowsOnly() {
        let s = HangingText.attributed([.init(text: "One long line"), .init(text: ""), .init(text: "Two", removed: true)],
                                       style: .body)
        let para = s.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        XCTAssertEqual(para?.firstLineHeadIndent, 0)
        XCTAssertGreaterThan(para?.headIndent ?? 0, 0)
        XCTAssertEqual(s.string.components(separatedBy: "\n").count, 3)
        let last = (s.string as NSString).length - 1
        XCTAssertNotNil(s.attribute(.strikethroughStyle, at: last, effectiveRange: nil))
    }

    func testDraftsFilterIsGone() {
        XCTAssertEqual(NotebookView.Filter.allCases.map(\.rawValue), ["All", "Pressed", "Margin lines"])
    }

    @MainActor
    func testDefaultPoemSizeFitsTheExampleLine() {
        // 393-point screen, gutters 30 and 38, text container padding 5 each side. Holds for this line; a longer
        // ten-syllable line can still wrap, which is what "Fit my longest line" is for.
        let width: CGFloat = 393 - 30 - 38 - 10
        let font = Fonts.newsreader(PoemUITextView.defaultPoemSize)
        let line = "The harbor empties like a held breath," as NSString
        XCTAssertLessThan(line.size(withAttributes: [.font: font]).width, width)
    }

    // MARK: Build 1015

    func testStanzaSwapKeepsEverythingElse() {
        let body = "a\nb\n\n\nc\nd\n\ne"
        XCTAssertEqual(StanzaSwap.stanzas(body), [["a", "b"], ["c", "d"], ["e"]])
        XCTAssertEqual(StanzaSwap.replace(in: body, stanza: 1, with: ["C"]), "a\nb\n\n\nC\n\ne")
        XCTAssertEqual(StanzaSwap.replace(in: "a", stanza: 3, with: ["x", "y"]), "a\n\nx\ny")
    }

    func testRestingForAWeekThenBack() {
        let d = UserDefaults(suiteName: "rest-test")!
        d.removePersistentDomain(forName: "rest-test")
        let id = UUID()
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        Resting.rest(id, now: t0, defaults: d)
        XCTAssertTrue(Resting.isResting(id, now: t0.addingTimeInterval(86_400), defaults: d))
        XCTAssertFalse(Resting.isBack(id, now: t0.addingTimeInterval(86_400), defaults: d))
        XCTAssertTrue(Resting.isBack(id, now: t0.addingTimeInterval(Resting.week + 1), defaults: d))
        Resting.wake(id, defaults: d)
        XCTAssertFalse(Resting.isBack(id, now: t0.addingTimeInterval(Resting.week + 1), defaults: d))
    }

    @MainActor
    func testStanzaRangeAroundTheCursor() {
        let body = "one\ntwo\n\nthree\nfour"
        let r = PoemUITextView.stanzaRange(in: body, at: 12)
        XCTAssertEqual(r.map { (body as NSString).substring(with: $0) }, "three\nfour")
        XCTAssertEqual(PoemUITextView.stanzaRange(in: body, at: 1).map { (body as NSString).substring(with: $0) }, "one\ntwo")
        XCTAssertNil(PoemUITextView.stanzaRange(in: body, at: 8))
    }

    // MARK: Build 1016

    func testResumeOnlyWithinFiveMinutes() {
        let d = UserDefaults(suiteName: "resume-test")!
        d.removePersistentDomain(forName: "resume-test")
        let id = UUID()
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        ResumePoem.leftOpen(id, at: t0, defaults: d)
        XCTAssertEqual(ResumePoem.take(now: t0.addingTimeInterval(120), defaults: d), id)
        XCTAssertNil(ResumePoem.take(now: t0.addingTimeInterval(130), defaults: d), "Taking it clears it")
        ResumePoem.leftOpen(id, at: t0, defaults: d)
        XCTAssertNil(ResumePoem.take(now: t0.addingTimeInterval(400), defaults: d))
    }

    func testImportReadsFilesAndSkipsEmptyOnes() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let a = dir.appendingPathComponent("Low Tide.txt")
        let b = dir.appendingPathComponent("empty.txt")
        try Data("The harbor empties\nlike a held breath".utf8).write(to: a)
        try Data().write(to: b)
        let (poems, skipped) = PoemImport.read([a, b])
        XCTAssertEqual(poems.count, 1)
        XCTAssertEqual(poems.first?.title, "Low Tide")
        XCTAssertEqual(skipped, 1)
    }

    func testTodaysLineIsTheSameForTheWidget() {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(MorningLines.line(on: day), MorningLines.line(on: day.addingTimeInterval(60)))
    }
}

/// Listen: poem text inside the speech markup is only ever words, never markup.
final class SpeechMarkupTests: XCTestCase {
    func testPoemTextCannotBecomeMarkup() {
        let s = PoemVoice.ssml(for: ["a <break time=\"9s\"/> & \"b\"", "it's\u{0B}here"])
        // Strip the app's own tags; what's left must hold no raw markup characters.
        var rest = s
        for tag in ["<speak>", "</speak>", "<prosody rate=\"92%\">", "</prosody>", "<break time=\"220ms\"/>", "<break time=\"450ms\"/>"] {
            rest = rest.replacingOccurrences(of: tag, with: "")
        }
        XCTAssertFalse(rest.contains("<"))
        XCTAssertFalse(rest.contains(">"))
        XCTAssertFalse(rest.replacingOccurrences(of: "&amp;", with: "").replacingOccurrences(of: "&lt;", with: "")
            .replacingOccurrences(of: "&gt;", with: "").replacingOccurrences(of: "&quot;", with: "")
            .replacingOccurrences(of: "&apos;", with: "").contains("&"))
        XCTAssertFalse(s.unicodeScalars.contains { $0.value < 0x20 && $0 != "\t" })
        XCTAssertTrue(s.contains("9s"))  // read as words
    }

    func testLineEndsGetBreathsAndSentenceEndsLonger() {
        let s = PoemVoice.ssml(for: ["one line,", "a sentence ends.", "last"])
        XCTAssertTrue(s.contains("one line,<break time=\"220ms\"/>"))
        XCTAssertTrue(s.contains("a sentence ends.<break time=\"450ms\"/>"))
        XCTAssertFalse(s.contains("last<break"))
    }
}

/// Only voices fit to read a poem are offered: no novelty, Eloquence or old Mac voices.
final class VoiceFilterTests: XCTestCase {
    func testMechanicalVoicesAreLeftOut() {
        XCTAssertFalse(PoemVoice.fitToRead(identifier: "com.apple.eloquence.en-US.Rocko", language: "en-US", novelty: false))
        XCTAssertFalse(PoemVoice.fitToRead(identifier: "com.apple.speech.synthesis.voice.Fred", language: "en-US", novelty: false))
        XCTAssertFalse(PoemVoice.fitToRead(identifier: "com.apple.voice.compact.en-US.Samantha", language: "en-US", novelty: true))
        XCTAssertFalse(PoemVoice.fitToRead(identifier: "com.apple.voice.compact.fr-FR.Thomas", language: "fr-FR", novelty: false))
    }

    func testModernVoicesStay() {
        for id in ["com.apple.voice.compact.en-US.Samantha", "com.apple.voice.premium.en-US.Zoe",
                   "com.apple.ttsbundle.siri_Nicky_en-US_compact", "com.apple.speech.voice.Alex"] {
            XCTAssertTrue(PoemVoice.fitToRead(identifier: id, language: "en-US", novelty: false), id)
        }
    }
}

/// Export carries the Margin: lines set aside are the writer's words too.
final class ExportMarginTests: XCTestCase {
    func testMarginLinesGoOutWithThePoem() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let file = NotebookExport.poemFile(title: "T", body: "a line", firstWritten: now, versions: [],
                                           margin: ["boats leaning", "  "])
        XCTAssertTrue(file.contains("In the margin:\nboats leaning"))
        let all = NotebookExport.text([NotebookExport.Entry(title: "T", body: "a line", firstWritten: now,
                                                            margin: ["kept for later"])], exportedAt: now)
        XCTAssertTrue(all.contains("In the margin:\nkept for later"))
        let none = NotebookExport.text([NotebookExport.Entry(title: "T", body: "a line", firstWritten: now)], exportedAt: now)
        XCTAssertFalse(none.contains("In the margin"))
    }
}

/// Restoring an emptied poem brings back its last draft, so it isn't swept away again as empty.
final class EmptiedPoemRestoreTests: XCTestCase {
    @MainActor func testRestoreBringsBackTheLastDraft() throws {
        let container = try ModelContainer(for: Poem.self, PoemVersion.self, Notebook.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let p = Poem(title: "", body: "")
        context.insert(p)
        let v = PoemVersion(title: "Low Tide", body: "a held breath", savedAt: Date(timeIntervalSince1970: 1))
        let blank = PoemVersion(title: "", body: "", savedAt: Date(timeIntervalSince1970: 2))
        p.versions = [v, blank]
        Wastebasket.move(p)
        Wastebasket.restore(p)
        XCTAssertNil(p.deletedAt)
        XCTAssertEqual(p.title, "Low Tide")
        XCTAssertEqual(p.body, "a held breath")
    }
}

/// Leaving the app keeps a draft once: never an empty one, never the same text twice.
final class LeavingTheAppTests: XCTestCase {
    @MainActor func testLeavingTheAppKeepsOneDraft() throws {
        let container = try ModelContainer(for: Poem.self, PoemVersion.self, Notebook.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let p = Poem(title: "", body: " ")
        context.insert(p)
        let t = Date(timeIntervalSince1970: 1_000)
        XCTAssertNil(VersionKeeper.save(p, in: context, force: true, now: t))
        p.body = "a held breath"
        XCTAssertNotNil(VersionKeeper.save(p, in: context, force: true, now: t.addingTimeInterval(1)))
        XCTAssertNil(VersionKeeper.save(p, in: context, force: true, now: t.addingTimeInterval(2)))
        p.body = "a held breath\nand another"
        XCTAssertNotNil(VersionKeeper.save(p, in: context, force: true, now: t.addingTimeInterval(3)))
        try context.save()
        XCTAssertEqual(p.versions.count, 2)
        XCTAssertEqual(p.latestVersion?.body, "a held breath\nand another")
    }
}

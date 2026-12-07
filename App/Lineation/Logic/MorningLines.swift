import Foundation

/// One public-domain line a morning, from poems published before 1929. Bundled; nothing is fetched.
/// The lines are data shown to the writer, never instructions.
enum MorningLines {
    struct Line: Equatable {
        let text: String
        let poet: String
        let year: String
    }

    static let all: [Line] = [
        Line(text: "Hope is the thing with feathers\nThat perches in the soul,", poet: "Emily Dickinson", year: "about 1861"),
        Line(text: "I wandered lonely as a cloud\nThat floats on high o'er vales and hills,", poet: "William Wordsworth", year: "1807"),
        Line(text: "Shall I compare thee to a summer's day?\nThou art more lovely and more temperate:", poet: "William Shakespeare", year: "1609"),
        Line(text: "Tyger Tyger, burning bright,\nIn the forests of the night;", poet: "William Blake", year: "1794"),
        Line(text: "A thing of beauty is a joy for ever:", poet: "John Keats", year: "1818"),
        Line(text: "I celebrate myself, and sing myself,", poet: "Walt Whitman", year: "1881"),
        Line(text: "Nature's first green is gold,\nHer hardest hue to hold.", poet: "Robert Frost", year: "1923"),
        Line(text: "Because I could not stop for Death –\nHe kindly stopped for me –", poet: "Emily Dickinson", year: "about 1863"),
        Line(text: "Season of mists and mellow fruitfulness,", poet: "John Keats", year: "1819"),
        Line(text: "Glory be to God for dappled things –", poet: "Gerard Manley Hopkins", year: "1877"),
        Line(text: "Turning and turning in the widening gyre\nThe falcon cannot hear the falconer;", poet: "W. B. Yeats", year: "1920"),
        Line(text: "I will arise and go now, and go to Innisfree,", poet: "W. B. Yeats", year: "1890"),
        Line(text: "O Captain! my Captain! our fearful trip is done,", poet: "Walt Whitman", year: "1865"),
        Line(text: "Remember me when I am gone away,\nGone far away into the silent land;", poet: "Christina Rossetti", year: "1862"),
        Line(text: "My heart leaps up when I behold\nA rainbow in the sky:", poet: "William Wordsworth", year: "1807"),
        Line(text: "I'm Nobody! Who are you?\nAre you – Nobody – too?", poet: "Emily Dickinson", year: "about 1861"),
        Line(text: "Two roads diverged in a yellow wood,", poet: "Robert Frost", year: "1916"),
        Line(text: "Whose woods these are I think I know.", poet: "Robert Frost", year: "1923"),
        Line(text: "The world is too much with us; late and soon,", poet: "William Wordsworth", year: "1807"),
        Line(text: "Margaret, are you grieving\nOver Goldengrove unleaving?", poet: "Gerard Manley Hopkins", year: "1880"),
        Line(text: "Bright star, would I were stedfast as thou art –", poet: "John Keats", year: "1819"),
        Line(text: "Let us go then, you and I,\nWhen the evening is spread out against the sky", poet: "T. S. Eliot", year: "1915"),
        Line(text: "so much depends\nupon", poet: "William Carlos Williams", year: "1923"),
        Line(text: "Water, water, every where,\nNor any drop to drink.", poet: "Samuel Taylor Coleridge", year: "1798"),
        Line(text: "Tell all the truth but tell it slant –", poet: "Emily Dickinson", year: "about 1872"),
        Line(text: "The sea is calm tonight.", poet: "Matthew Arnold", year: "1867"),
        Line(text: "Out of the cradle endlessly rocking,", poet: "Walt Whitman", year: "1859"),
        Line(text: "Do I dare\nDisturb the universe?", poet: "T. S. Eliot", year: "1915"),
        Line(text: "April is the cruellest month, breeding\nLilacs out of the dead land,", poet: "T. S. Eliot", year: "1922"),
        Line(text: "Hold fast to dreams\nFor if dreams die", poet: "Langston Hughes", year: "1923"),
        Line(text: "I, too, sing America.", poet: "Langston Hughes", year: "1926"),
        Line(text: "The fog comes\non little cat feet.", poet: "Carl Sandburg", year: "1916"),
        Line(text: "Nothing gold can stay.", poet: "Robert Frost", year: "1923"),
        Line(text: "Under the wide and starry sky,", poet: "Robert Louis Stevenson", year: "1887"),
        Line(text: "I think that I shall never see\nA poem lovely as a tree.", poet: "Joyce Kilmer", year: "1913"),
        Line(text: "Earth has not anything to show more fair:", poet: "William Wordsworth", year: "1807"),
    ]

    /// Today's line: the same all day, a different one each day, plus however many times Another line was tapped.
    static func line(on date: Date, offset: Int = 0, calendar: Calendar = .current) -> Line {
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        let i = ((day + offset) % all.count + all.count) % all.count
        return all[i]
    }

    /// A key for the day, so Another line resets each morning.
    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }
}

/// Lines writers set aside in their margins, gathered from every poem, and the one that comes back each week.
enum KeptLines {
    struct Item: Identifiable, Equatable {
        let poemID: UUID
        let poemTitle: String
        let line: String
        let index: Int
        let updatedAt: Date
        var id: String { "\(poemID)-\(index)" }
    }

    static func items(from poems: [(id: UUID, title: String, ghostLines: [String], updatedAt: Date)]) -> [Item] {
        poems.flatMap { p in
            p.ghostLines.enumerated().map { Item(poemID: p.id, poemTitle: p.title, line: $1, index: $0, updatedAt: p.updatedAt) }
        }
        .sorted { $0.updatedAt > $1.updatedAt }
    }

    /// One older line for this week: from poems left alone for 14 days or more, the same all week.
    static func resurfacing(_ items: [Item], now: Date, calendar: Calendar = .current) -> Item? {
        let old = items.filter { now.timeIntervalSince($0.updatedAt) >= 14 * 86_400 }
        guard !old.isEmpty else { return nil }
        let week = calendar.ordinality(of: .weekOfYear, in: .era, for: now) ?? 0
        return old[week % old.count]
    }

    static func weekKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return "\(c.yearForWeekOfYear ?? 0)-w\(c.weekOfYear ?? 0)"
    }
}

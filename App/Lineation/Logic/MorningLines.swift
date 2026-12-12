import Foundation

/// One line a day, public domain everywhere: published before 1931 (the US line in 2026) by writers who died more
/// than 70 years ago (the rule in most other countries). Bundled; nothing is fetched.
/// The lines are data shown to the writer, never instructions.
enum MorningLines {
    struct Line: Equatable {
        let text: String
        let poet: String
        let year: String
        /// The year the writer died; a translator's too, when a line is translated.
        let died: Int
        var translatorDied: Int? = nil
    }

    static let all: [Line] = [
        Line(text: "Hope is the thing with feathers\nThat perches in the soul,", poet: "Emily Dickinson", year: "1891", died: 1886),
        Line(text: "I wandered lonely as a cloud\nThat floats on high o\u{2019}er vales and hills,", poet: "William Wordsworth", year: "1807", died: 1850),
        Line(text: "Shall I compare thee to a summer\u{2019}s day?\nThou art more lovely and more temperate:", poet: "William Shakespeare", year: "1609", died: 1616),
        Line(text: "Tyger Tyger, burning bright,\nIn the forests of the night;", poet: "William Blake", year: "1794", died: 1827),
        Line(text: "A thing of beauty is a joy for ever:", poet: "John Keats", year: "1818", died: 1821),
        Line(text: "I celebrate myself, and sing myself,", poet: "Walt Whitman", year: "1881", died: 1892),
        Line(text: "Because I could not stop for Death,\nHe kindly stopped for me;", poet: "Emily Dickinson", year: "1890", died: 1886),
        Line(text: "Season of mists and mellow fruitfulness,", poet: "John Keats", year: "1820", died: 1821),
        Line(text: "Glory be to God for dappled things\u{2014}", poet: "Gerard Manley Hopkins", year: "1918", died: 1889),
        Line(text: "Turning and turning in the widening gyre\nThe falcon cannot hear the falconer;", poet: "W. B. Yeats", year: "1920", died: 1939),
        Line(text: "I will arise and go now, and go to Innisfree,", poet: "W. B. Yeats", year: "1890", died: 1939),
        Line(text: "O Captain! my Captain! our fearful trip is done,", poet: "Walt Whitman", year: "1865", died: 1892),
        Line(text: "Remember me when I am gone away,\nGone far away into the silent land;", poet: "Christina Rossetti", year: "1862", died: 1894),
        Line(text: "My heart leaps up when I behold\nA rainbow in the sky:", poet: "William Wordsworth", year: "1807", died: 1850),
        Line(text: "I\u{2019}m nobody! Who are you?\nAre you nobody, too?", poet: "Emily Dickinson", year: "1891", died: 1886),
        Line(text: "The world is too much with us; late and soon,", poet: "William Wordsworth", year: "1807", died: 1850),
        Line(text: "Margaret, are you grieving\nOver Goldengrove unleaving?", poet: "Gerard Manley Hopkins", year: "1918", died: 1889),
        Line(text: "Bright star, would I were stedfast as thou art\u{2014}", poet: "John Keats", year: "1838", died: 1821),
        Line(text: "Water, water, every where,\nNor any drop to drink.", poet: "Samuel Taylor Coleridge", year: "1817", died: 1834),
        Line(text: "The sea is calm to-night.", poet: "Matthew Arnold", year: "1867", died: 1888),
        Line(text: "Out of the cradle endlessly rocking,", poet: "Walt Whitman", year: "1871", died: 1892),
        Line(text: "Under the wide and starry sky,", poet: "Robert Louis Stevenson", year: "1887", died: 1894),
        Line(text: "I think that I shall never see\nA poem lovely as a tree.", poet: "Joyce Kilmer", year: "1913", died: 1918),
        Line(text: "Earth has not anything to show more fair:", poet: "William Wordsworth", year: "1807", died: 1850),
        Line(text: "Woman much missed, how you call to me, call to me,", poet: "Thomas Hardy", year: "1914", died: 1928),
        Line(text: "Loveliest of trees, the cherry now\nIs hung with bloom along the bough,", poet: "A. E. Housman", year: "1896", died: 1936),
        Line(text: "There will come soft rains and the smell of the ground,", poet: "Sara Teasdale", year: "1918", died: 1933),
        Line(text: "My candle burns at both ends;\nIt will not last the night;", poet: "Edna St. Vincent Millay", year: "1920", died: 1950),
        Line(text: "If I should die, think only this of me:", poet: "Rupert Brooke", year: "1915", died: 1915),
        Line(text: "What passing-bells for these who die as cattle?", poet: "Wilfred Owen", year: "1920", died: 1918),
        Line(text: "No coward soul is mine,", poet: "Emily Bront\u{00EB}", year: "1850", died: 1848),
        Line(text: "I met a traveller from an antique land", poet: "Percy Bysshe Shelley", year: "1818", died: 1822),
        Line(text: "Ring out, wild bells, to the wild sky,", poet: "Alfred, Lord Tennyson", year: "1850", died: 1892),
        Line(text: "How do I love thee? Let me count the ways.", poet: "Elizabeth Barrett Browning", year: "1850", died: 1861),
        Line(text: "We wear the mask that grins and lies,", poet: "Paul Laurence Dunbar", year: "1896", died: 1906),
        Line(text: "Where the mind is without fear and the head is held high;", poet: "Rabindranath Tagore", year: "1912", died: 1941),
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

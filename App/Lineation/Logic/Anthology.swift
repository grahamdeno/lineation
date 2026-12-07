import Foundation
import UIKit

/// A year's poems, typeset as a small book: a cover, the contents, then each poem on its own pages.
enum Anthology {
    struct Entry: Equatable {
        var title: String
        var lines: [String]
        var firstWritten: Date
    }

    /// The year's poems in the order they were first written.
    static func entries(_ poems: [(title: String, body: String, firstWritten: Date, isExample: Bool)], year: Int,
                        calendar: Calendar = .current) -> [Entry] {
        poems.filter { !$0.isExample && calendar.component(.year, from: $0.firstWritten) == year && !PoemText.isBlank($0.body) }
            .sorted { $0.firstWritten < $1.firstWritten }
            .map { Entry(title: $0.title.trimmingCharacters(in: .whitespaces).isEmpty ? "Untitled" : $0.title,
                         lines: PoemText.pressLines($0.body), firstWritten: $0.firstWritten) }
    }

    static func lineCount(_ entries: [Entry]) -> Int {
        entries.reduce(0) { $0 + $1.lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count }
    }

    /// The PDF: cover, contents, poems. Uses the given style, so Plain keeps it free.
    static func pdf(_ entries: [Entry], year: Int, name: String, style: PressStyle, options: PressOptions) -> Data {
        let size = PressFormat.pdfPage.size
        let bounds = CGRect(origin: .zero, size: size)
        return UIGraphicsPDFRenderer(bounds: bounds).pdfData { ctx in
            ctx.beginPage()
            style.ground.setFill()
            UIRectFill(bounds)
            let center = NSMutableParagraphStyle()
            center.alignment = .center
            func draw(_ text: String, font: UIFont, color: UIColor, y: CGFloat) {
                NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: center])
                    .draw(in: CGRect(x: 72, y: y, width: size.width - 144, height: font.lineHeight * 3))
            }
            draw(String(year), font: Theme.serif(18), color: style.secondary, y: 250)
            draw("The Year in Lines", font: Theme.serif(40, weight: .medium), color: style.ink, y: 290)
            let who = name.trimmingCharacters(in: .whitespaces)
            if !who.isEmpty { draw("poems by \(who)", font: Fonts.newsreader(18, italic: true), color: style.secondary, y: 360) }

            ctx.beginPage()
            style.ground.setFill()
            UIRectFill(bounds)
            var y: CGFloat = 96
            NSAttributedString(string: "Contents", attributes: [.font: Theme.serif(22, weight: .medium), .foregroundColor: style.ink])
                .draw(at: CGPoint(x: 72, y: y))
            y += 48
            for e in entries {
                if y > size.height - 90 {
                    ctx.beginPage(); style.ground.setFill(); UIRectFill(bounds); y = 96
                }
                NSAttributedString(string: e.title, attributes: [.font: Theme.serif(14), .foregroundColor: style.ink])
                    .draw(in: CGRect(x: 72, y: y, width: size.width - 144, height: 20))
                y += 24
            }

            for e in entries {
                let content = CardContent(title: e.title, lines: e.lines, firstWritten: e.firstWritten)
                var opts = options
                opts.showCredit = false
                let layout = PressCard.pdfLayout(content, options: opts)
                for i in layout.pages.indices {
                    ctx.beginPage()
                    PressCard.drawPDFPage(i, of: layout, content: content, style: style, options: opts)
                }
            }
        }
    }
}

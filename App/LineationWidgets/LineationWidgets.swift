import AppIntents
import SwiftUI
import WidgetKit

/// Today's line on the Home Screen, and a New poem control for the Lock Screen and Control Center.
/// Both use only the lines bundled with the app: no poems are shared with the widget, nothing is fetched.
@main
struct LineationWidgets: WidgetBundle {
    var body: some Widget {
        TodaysLineWidget()
        NewPoemControl()
    }
}

struct TodaysLineEntry: TimelineEntry {
    let date: Date
    let line: MorningLines.Line
}

struct TodaysLineProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodaysLineEntry {
        TodaysLineEntry(date: .now, line: MorningLines.all[0])
    }

    func getSnapshot(in context: Context, completion: @escaping (TodaysLineEntry) -> Void) {
        completion(TodaysLineEntry(date: .now, line: MorningLines.line(on: .now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodaysLineEntry>) -> Void) {
        let now = Date.now
        let entry = TodaysLineEntry(date: now, line: MorningLines.line(on: now))
        // A new line each day, after midnight.
        let tomorrow = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400)).addingTimeInterval(60)
        completion(Timeline(entries: [entry], policy: .after(tomorrow)))
    }
}

struct TodaysLineWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodaysLine", provider: TodaysLineProvider()) { entry in
            TodaysLineView(entry: entry)
        }
        .configurationDisplayName("Today\u{2019}s line")
        .description("One line a day from a poet long out of copyright. Tap to start a poem from it.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private let plum = Color(red: 0x4F / 255, green: 0x24 / 255, blue: 0x63 / 255)
private let plumInk = Color(red: 0x4A / 255, green: 0x1C / 255, blue: 0x5C / 255)
private let plumNight = Color(red: 0xD8 / 255, green: 0xC6 / 255, blue: 0xEA / 255)

struct TodaysLineView: View {
    let entry: TodaysLineEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(intent: NewPoemIntent(epigraph: entry.line.text.replacingOccurrences(of: "\n", with: " / "),
                                     poet: entry.line.poet)) {
            content
        }
        .buttonStyle(.plain)
        .containerBackground(for: .widget) { scheme == .dark ? Color(white: 0.1) : Color.white }
        .accessibilityLabel("Today\u{2019}s line: \(entry.line.text), \(entry.line.poet). Starts a poem from it.")
    }

    @ViewBuilder private var content: some View {
        if family == .accessoryRectangular {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.line.text.components(separatedBy: "\n").first ?? "")
                    .font(.system(.body, design: .serif).italic())
                    .lineLimit(2)
                Text(entry.line.poet).font(.caption2)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("Today\u{2019}s line").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(entry.line.text)
                    .font(.system(family == .systemSmall ? .callout : .body, design: .serif).italic())
                    .foregroundStyle(scheme == .dark ? plumNight : plumInk)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                HStack {
                    Text(entry.line.poet).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 4)
                    if family != .systemSmall {
                        Text("Start a poem").font(.caption.weight(.semibold)).foregroundStyle(scheme == .dark ? plumNight : plum)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// New poem, for the Lock Screen, Control Center and the Action button.
struct NewPoemControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.grahamdeno.lineation.newPoem") {
            ControlWidgetButton(action: NewPoemIntent()) {
                Label("New poem", systemImage: "square.and.pencil")
            }
        }
        .displayName("New poem")
        .description("Start a poem in Lineation.")
    }
}

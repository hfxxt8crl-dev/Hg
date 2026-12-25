import WidgetKit
import SwiftUI

struct DolphyEntry: TimelineEntry {
    let date: Date
    let favorites: Int
    let recents: Int
}

struct DolphyProvider: TimelineProvider {
    private let suite = UserDefaults(suiteName: "group.com.dolphy.app")

    func placeholder(in context: Context) -> DolphyEntry {
        DolphyEntry(date: Date(), favorites: 3, recents: 2)
    }

    func getSnapshot(in context: Context, completion: @escaping (DolphyEntry) -> Void) {
        completion(current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DolphyEntry>) -> Void) {
        let entry = current()
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(900))))
    }

    private func current() -> DolphyEntry {
        let favorites = suite?.integer(forKey: "widget.favorites") ?? 0
        let recents = suite?.integer(forKey: "widget.recents") ?? 0
        return DolphyEntry(date: Date(), favorites: favorites, recents: recents)
    }
}

struct DolphyWidgetView: View {
    var entry: DolphyEntry

    @ViewBuilder
    var body: some View {
        if #available(iOSApplicationExtension 17.0, *) {
            widgetContent
                .containerBackground(.fill.tertiary, for: .widget)
        } else {
            widgetContent
                .background(Color.gray.opacity(0.2))
        }
    }

    private var widgetContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "dot.radiowaves.left.and.right")
                Text("Dolphy").font(.headline)
            }
            Text("\(entry.favorites) favorites").font(.caption)
            Text("\(entry.recents) recent commands").font(.caption2).foregroundStyle(.secondary)
            Spacer()
            Link(destination: URL(string: "dolphy://infrared")!) {
                Text("Open remotes").font(.caption2.weight(.semibold))
            }
        }
        .padding()
    }
}

@main
struct DolphyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DolphyWidget", provider: DolphyProvider()) { entry in
            DolphyWidgetView(entry: entry)
        }
        .configurationDisplayName("Dolphy")
        .description("IR favorites and recent commands")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

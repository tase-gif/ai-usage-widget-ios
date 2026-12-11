import SwiftUI
import WidgetKit

struct UsageEntry: TimelineEntry {
    let date: Date
    let reading: UsageReading?
}

struct UsageProvider: TimelineProvider {
    func placeholder(in context: Context) -> UsageEntry {
        UsageEntry(date: Date(), reading: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        Task {
            let reading = await UsageService.fetch()
            completion(UsageEntry(date: Date(), reading: reading))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        Task {
            let reading = await UsageService.fetch()
            let now = Date()
            completion(Timeline(entries: [UsageEntry(date: now, reading: reading)],
                                policy: .after(nextRefreshDate(from: now))))
        }
    }
}

private struct UsageWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: UsageEntry

    var body: some View {
        if family == .systemSmall {
            SmallUsageMeters(rows: entry.reading?.payload.rows ?? [])
                .containerBackground(for: .widget) { SmallUsageMeters.backdrop }
        } else {
            mediumContent
        }
    }

    private var mediumContent: some View {
        Group {
            if let reading = entry.reading {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(reading.payload.rows.prefix(2)) { row in
                        usageRow(row, detail: row.resetText)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(reading.payload.rows.dropFirst(2)) { row in
                            usageRow(row, detail: row.note)
                        }
                    }
                    Text("Updated \(reading.payload.updated) JST")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                Text(UsageService.emptyMessage)
                    .font(.caption)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(11)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .containerBackground(for: .widget) { Color(white: 0.067) }
    }

    private func usageRow(_ row: UsageRow, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(row.name).fontWeight(.semibold)
                Spacer(minLength: 4)
                Text(row.percentage).fontWeight(.bold).monospacedDigit()
            }
            .font(.caption)
            UsageBar(row: row, height: 4)
            Text(detail ?? "—")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

@main
struct AIUsageHomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AIUsageWidget", provider: UsageProvider()) { entry in
            UsageWidgetView(entry: entry)
        }
        .configurationDisplayName("AI Usage")
        .description("Remaining usage for Muse, Codex, cdPool, and txPool.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

import SwiftUI
import WidgetKit

@main
struct AIUsageWidgetApp: App {
    var body: some Scene {
        WindowGroup {
            UsageScreen()
                .preferredColorScheme(.dark)
        }
    }
}

private struct UsageScreen: View {
    @State private var reading = UsageService.cached()
    @State private var refreshing = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let reading {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Updated \(reading.payload.updated) JST")
                            Text("Fetched locally at \(reading.fetchedAt.formatted(date: .abbreviated, time: .shortened))")
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                        ForEach(reading.payload.rows) { row in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(row.name).font(.headline)
                                    Spacer()
                                    Text(row.percentage).font(.system(.largeTitle, design: .rounded, weight: .bold))
                                        .monospacedDigit()
                                }
                                UsageBar(row: row, height: 8)
                                if let reset = row.resetText { Text(reset).font(.subheadline) }
                                if let note = row.note, !note.isEmpty {
                                    Text(note).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                            .padding(16)
                            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                        }
                    } else if refreshing {
                        ProgressView("Fetching usage")
                    } else {
                        Text(UsageService.emptyMessage).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .background(Color(white: 0.067).ignoresSafeArea())
            .navigationTitle("AI Usage")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await refresh() }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    .disabled(refreshing)
                }
            }
            .refreshable { await refresh() }
            .task { await refresh() }
        }
    }

    @MainActor
    private func refresh() async {
        guard !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        if let result = await UsageService.fetch() {
            reading = result
            WidgetCenter.shared.reloadTimelines(ofKind: "AIUsageWidget")
        }
    }
}

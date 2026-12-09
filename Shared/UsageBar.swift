import SwiftUI

struct UsageBar: View {
    let row: UsageRow
    let height: CGFloat

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.16))
                if let progress = row.progress {
                    Capsule()
                        .fill(row.name == "Codex" ? Color.red : Color.blue)
                        .frame(width: geometry.size.width * CGFloat(progress))
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

import SwiftUI

struct UsageBar: View {
    let row: UsageRow
    let height: CGFloat

    private var fillColor: Color {
        switch row.name {
        case "Codex": return Color(red: 216.0 / 255, green: 195.0 / 255, blue: 165.0 / 255)
        case "Pool": return Color(red: 74.0 / 255, green: 222.0 / 255, blue: 128.0 / 255)
        default: return .blue
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.16))
                if let progress = row.progress {
                    Capsule()
                        .fill(fillColor)
                        .frame(width: geometry.size.width * CGFloat(progress))
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

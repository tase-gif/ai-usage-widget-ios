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
                        .fill(UsageColors.bar(for: row.name))
                        .frame(width: geometry.size.width * CGFloat(progress))
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

enum UsageColors {
    static func bar(for name: String) -> Color {
        switch name {
        case "Codex": return rgb(216, 195, 165)
        case "cdPool": return rgb(45, 212, 191)
        case "txPool": return rgb(74, 222, 128)
        default: return .blue
        }
    }

    static func meter(for name: String) -> Color {
        name == "Muse" ? rgb(77, 163, 255) : bar(for: name)
    }

    private static func rgb(_ red: Double, _ green: Double, _ blue: Double) -> Color {
        Color(red: red / 255, green: green / 255, blue: blue / 255)
    }
}

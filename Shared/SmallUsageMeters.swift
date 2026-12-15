import Foundation
import SwiftUI

struct SmallUsageMeters: View {
    let rows: [UsageRow]

    private static let meters: [Meter] = [
        Meter(name: "Muse", label: "MUSE", x: 185, y: 213),
        Meter(name: "Codex", label: "CODEX", x: 535, y: 213),
        Meter(name: "cdPool", label: "cdPool", x: 185, y: 533),
        Meter(name: "txPool", label: "txPool", x: 535, y: 533)
    ]

    private static let numberFormat = FloatingPointFormatStyle<Double>.number
        .locale(Locale(identifier: "en_US_POSIX"))
        .grouping(.never)
        .precision(.fractionLength(0))

    var body: some View {
        GeometryReader { geometry in
            let measured = min(geometry.size.width, geometry.size.height)
            let side: CGFloat = measured.isFinite && measured > 0 ? measured : 155
            let scale = side / 720

            ZStack {
                ForEach(Self.meters) { meter in
                    let row = rows.first { $0.name == meter.name }
                    let x = (meter.x - 360) * scale
                    let y = (meter.y - 360) * scale

                    dial(progress: row?.progress, color: meter.color, scale: scale)
                        .offset(x: x, y: y)

                    Text(verbatim: meter.label)
                        .font(MeterFont.font(size: 32 * scale))
                        .foregroundStyle(meter.color)
                        .fixedSize()
                        .offset(x: x, y: y - 162 * scale)

                    Text(verbatim: row?.left?.formatted(Self.numberFormat) ?? "—")
                        .font(MeterFont.font(size: 58 * scale))
                        .foregroundStyle(meter.color.opacity(0.95))
                        .shadow(color: meter.color.opacity(0.45), radius: 0.4)
                        .fixedSize()
                        .offset(x: x, y: y + 46 * scale)
                }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    static var backdrop: some View {
        LinearGradient(colors: [rgb(13, 17, 30).opacity(0.8), rgb(24, 30, 48).opacity(0.8)],
                       startPoint: .top, endPoint: .bottom)
    }

    private func dial(progress: Double?, color: Color, scale: CGFloat) -> some View {
        let center = CGPoint(x: 128 * scale, y: 128 * scale)
        let pivot = CGPoint(x: center.x, y: center.y - 18 * scale)

        return ZStack {
            Circle()
                .fill(Self.rgb(16, 20, 34))
                .overlay {
                    Circle().strokeBorder(Self.rgb(44, 52, 70), lineWidth: 4 * scale)
                }

            Path { ticks in
                for index in 0...10 {
                    let angle = -135 + 27 * Double(index)
                    ticks.move(to: point(from: center, distance: 94 * scale, degrees: angle))
                    ticks.addLine(to: point(from: center, distance: 111 * scale, degrees: angle))
                }
            }
            .stroke(Self.rgb(150, 160, 178), lineWidth: 3 * scale)

            if let progress {
                Path { needle in
                    needle.move(to: pivot)
                    needle.addLine(to: point(from: pivot, distance: 84 * scale, degrees: -135 + 270 * progress))
                }
                .stroke(color, lineWidth: 10 * scale)
            }

            Circle()
                .fill(color)
                .frame(width: 28 * scale, height: 28 * scale)
                .offset(y: -18 * scale)
        }
        .frame(width: 256 * scale, height: 256 * scale)
    }

    private func point(from center: CGPoint, distance: CGFloat, degrees: Double) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: center.x + distance * CGFloat(sin(radians)),
                       y: center.y - distance * CGFloat(cos(radians)))
    }

    private static func rgb(_ red: Double, _ green: Double, _ blue: Double) -> Color {
        Color(red: red / 255, green: green / 255, blue: blue / 255)
    }

    private struct Meter: Identifiable {
        let name: String
        let label: String
        let x: CGFloat
        let y: CGFloat
        var color: Color { UsageColors.meter(for: name) }
        var id: String { name }
    }
}

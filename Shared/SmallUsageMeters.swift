import Foundation
import SwiftUI

struct SmallUsageMeters: View {
    let rows: [UsageRow]

    private static let meters: [Meter] = [
        Meter(name: "Muse", x: 360, y: 216, color: rgb(77, 163, 255)),
        Meter(name: "Codex", x: 196, y: 508, color: rgb(216, 195, 165)),
        Meter(name: "Pool", x: 524, y: 508, color: rgb(74, 222, 128))
    ]

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let scale = side / 720
            ZStack(alignment: .topLeading) {
                ForEach(Self.meters) { meter in
                    let row = rows.first { $0.name == meter.name }
                    let format = FloatingPointFormatStyle<Double>.number
                        .locale(Locale(identifier: "en_US_POSIX"))
                        .grouping(.never)
                        .precision(.fractionLength(0))
                    let number = row?.left?.formatted(format) ?? "—"
                    ZStack(alignment: .topLeading) {
                        dial(progress: row?.progress, color: meter.color, scale: scale)
                            .frame(width: 256 * scale, height: 256 * scale)
                            .position(x: meter.x * scale, y: meter.y * scale)

                        Text(verbatim: meter.name.uppercased())
                            .font(MeterFont.font(size: 32 * scale))
                            .foregroundStyle(meter.color)
                            .position(x: meter.x * scale, y: (meter.y - 162) * scale)

                        Text(verbatim: number)
                            .font(MeterFont.font(size: 58 * scale))
                            .foregroundStyle(meter.color.opacity(0.95))
                            .shadow(color: meter.color.opacity(0.45), radius: 0.4)
                            .position(x: meter.x * scale, y: (meter.y + 46) * scale)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: meter.name))
                    .accessibilityValue(Text(verbatim: row?.percentage ?? "—"))
                }
            }
            .frame(width: side, height: side)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
    }

    static var backdrop: some View {
        LinearGradient(colors: [rgb(13, 17, 30), rgb(24, 30, 48)],
                       startPoint: .top, endPoint: .bottom)
            .overlay {
                GeometryReader { geometry in
                    RadialGradient(colors: [rgb(65, 101, 187).opacity(0.48), .clear],
                                   center: .topLeading, startRadius: geometry.size.width * 0.05,
                                   endRadius: geometry.size.width * 0.85)
                }
            }
    }

    private func dial(progress: Double?, color: Color, scale: CGFloat) -> some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let pivot = CGPoint(x: center.x, y: center.y - 18 * scale)
            let bounds = CGRect(origin: .zero, size: size).insetBy(dx: 2 * scale, dy: 2 * scale)
            let disk = Path(ellipseIn: bounds)
            context.fill(disk, with: .color(Self.rgb(16, 20, 34)))
            context.stroke(disk, with: .color(Self.rgb(44, 52, 70)), lineWidth: 4 * scale)

            var ticks = Path()
            for index in 0...10 {
                let angle = -135 + 27 * Double(index)
                ticks.move(to: point(from: center, distance: 94 * scale, degrees: angle))
                ticks.addLine(to: point(from: center, distance: 111 * scale, degrees: angle))
            }
            context.stroke(ticks, with: .color(Self.rgb(150, 160, 178)), lineWidth: 3 * scale)

            if let progress {
                var needle = Path()
                needle.move(to: pivot)
                needle.addLine(to: point(from: pivot, distance: 84 * scale, degrees: -135 + 270 * progress))
                context.stroke(needle, with: .color(color), lineWidth: 10 * scale)
            }

            let dot = CGRect(x: pivot.x - 14 * scale, y: pivot.y - 14 * scale,
                             width: 28 * scale, height: 28 * scale)
            context.fill(Path(ellipseIn: dot), with: .color(color))
        }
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
        let x: CGFloat
        let y: CGFloat
        let color: Color
        var id: String { name }
    }
}

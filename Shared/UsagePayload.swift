import Foundation

struct UsageRow: Identifiable {
    let name: String
    let left: Double?
    let reset: String?
    let note: String?
    var id: String { name }

    var percentage: String {
        guard let left else { return "—" }
        return left.formatted(.number.precision(.fractionLength(0...1))) + "%"
    }

    var progress: Double? {
        left.map { min(1, max(0, $0 / 100)) }
    }

    var resetText: String? {
        guard let reset, !reset.isEmpty else { return nil }
        return "Reset \(reset)"
    }
}

struct UsagePayload: Decodable {
    let updated: String
    let rows: [UsageRow]

    private enum Keys: String, CodingKey {
        case updated, services
        case claudeLeft = "claude_left", claudeReset = "claude_reset"
        case claudeExtraLeft = "claude_extra_left"
        case codexLeft = "codex_left", codexReset = "codex_reset"
        case cdPoolLeft = "cdpool_left", cdPoolNote = "cdpool_text"
        case txPoolLeft = "txpool_left", txPoolNote = "txpool_text"
    }

    private static func decodeLeft<Key: CodingKey>(
        from values: KeyedDecodingContainer<Key>, forKey key: Key
    ) throws -> Double? {
        if let number = try? values.decode(Double.self, forKey: key) {
            return number
        }
        guard let string = try values.decodeIfPresent(String.self, forKey: key) else {
            return nil
        }
        return Double(string.trimmingCharacters(in: .whitespacesAndNewlines))
            .flatMap { $0.isFinite ? $0 : nil }
    }

    private struct Service: Decodable {
        let name: String
        let left: Double?
        let reset: String?
        let note: String?

        private enum Keys: String, CodingKey { case name, left, reset, note }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: Keys.self)
            name = try values.decode(String.self, forKey: .name)
            reset = try values.decodeIfPresent(String.self, forKey: .reset)
            note = try values.decodeIfPresent(String.self, forKey: .note)

            left = try UsagePayload.decodeLeft(from: values, forKey: .left)
        }
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        updated = try values.decode(String.self, forKey: .updated)
        if let services = try? values.decode([Service].self, forKey: .services),
           !services.isEmpty {
            rows = ["Muse", "Codex", "cdPool", "txPool"].map { name in
                let service = services.first { $0.name == name }
                return UsageRow(name: name, left: service?.left, reset: service?.reset, note: service?.note)
            }
            return
        }

        let extra = try values.decodeIfPresent(Double.self, forKey: .claudeExtraLeft)
        rows = [
            UsageRow(name: "Muse",
                     left: try Self.decodeLeft(from: values, forKey: .claudeLeft),
                     reset: try values.decodeIfPresent(String.self, forKey: .claudeReset),
                     note: extra.map { "追加トークン残り\($0.formatted(.number))%" }),
            UsageRow(name: "Codex",
                     left: try Self.decodeLeft(from: values, forKey: .codexLeft),
                     reset: try values.decodeIfPresent(String.self, forKey: .codexReset),
                     note: nil),
            UsageRow(name: "cdPool",
                     left: try Self.decodeLeft(from: values, forKey: .cdPoolLeft),
                     reset: nil, note: try values.decodeIfPresent(String.self, forKey: .cdPoolNote)),
            UsageRow(name: "txPool",
                     left: try Self.decodeLeft(from: values, forKey: .txPoolLeft),
                     reset: nil, note: try values.decodeIfPresent(String.self, forKey: .txPoolNote))
        ]
    }
}

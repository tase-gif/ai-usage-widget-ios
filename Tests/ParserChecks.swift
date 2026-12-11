import Foundation

@main
struct ParserChecks {
    static func main() throws {
        let fixturePath = CommandLine.arguments.dropFirst().first ?? "Tests/sample-usage.json"
        let fixture = try Data(contentsOf: URL(fileURLWithPath: fixturePath))
        let decoder = JSONDecoder()
        let sample = try decoder.decode(UsagePayload.self, from: fixture)
        precondition(sample.updated == "12/9 18:55")
        precondition(sample.rows.map(\.name) == ["Muse", "Codex", "cdPool", "txPool"])
        precondition(sample.rows.map(\.left) == [78, 91, 81, 100])
        precondition(sample.rows[0].resetText == "Reset 12/15 21:57")
        precondition(sample.rows[2].note == "cdPool OK (7 models)")

        let numeric = Data("""
        {"updated":"12/9 18:55","claude_left":78,"codex_left":91,
         "services":[{"name":"Muse","left":78.5,"reset":null},
                     {"name":"Codex","left":null},{"name":"cdPool","left":0},{"name":"txPool","left":65}]}
        """.utf8)
        let variant = try decoder.decode(UsagePayload.self, from: numeric)
        precondition(variant.rows.map(\.left) == [78.5, nil, 0, 65])
        precondition(variant.rows[0].resetText == nil)

        let flat = Data("""
        {"updated":"12/9 18:55","claude_left":78,"claude_reset":"12/15 21:57",
         "claude_extra_left":75,"codex_left":null,"cdpool_left":"25","cdpool_text":"cdPool OK","txpool_left":null}
        """.utf8)
        let fallback = try decoder.decode(UsagePayload.self, from: flat)
        precondition(fallback.rows.map(\.left) == [78, nil, 25, nil])
        precondition(fallback.rows[2].note == "cdPool OK")

        let flatStrings = Data("""
        {"updated":"12/9 18:55","claude_left":"78.5","codex_left":" 91 ","cdpool_left":33,"txpool_left":"64"}
        """.utf8)
        let strings = try decoder.decode(UsagePayload.self, from: flatStrings)
        precondition(strings.rows.map(\.left) == [78.5, 91, 33, 64])

        let malformedServices = Data("""
        {"updated":"12/9 18:55","claude_left":78,"codex_left":"91","cdpool_left":17,"txpool_left":74,
         "services":[{"name":"Muse","left":10},{"name":"Codex","left":{}}]}
        """.utf8)
        let recovered = try decoder.decode(UsagePayload.self, from: malformedServices)
        precondition(recovered.rows.map(\.left) == [78, 91, 17, 74])

        let legacy = Data("""
        {"updated":"12/9 18:55","pool_left":99,
         "services":[{"name":"Muse","left":"78"},{"name":"Codex","left":"91"},
                     {"name":"Pool","left":"99"}]}
        """.utf8)
        let old = try decoder.decode(UsagePayload.self, from: legacy)
        precondition(old.rows.map(\.left) == [78, 91, nil, nil])

        let formatter = ISO8601DateFormatter()
        let cases = [
            ("2026-12-09T05:00:00+09:00", "2026-12-09T07:10:00+09:00"),
            ("2026-12-09T07:00:00+09:00", "2026-12-09T07:30:00+09:00"),
            ("2026-12-09T07:10:00+09:00", "2026-12-09T10:10:00+09:00"),
            ("2026-12-09T10:10:00+09:00", "2026-12-09T13:10:00+09:00"),
            ("2026-12-09T17:00:00+09:00", "2026-12-09T19:10:00+09:00"),
            ("2026-12-09T23:50:00+09:00", "2026-12-10T02:50:00+09:00")
        ]
        for (input, expected) in cases {
            precondition(nextRefreshDate(from: formatter.date(from: input)!) == formatter.date(from: expected),
                         "Unexpected refresh date for \(input)")
        }
        print("Parser and refresh schedule checks passed")
    }
}

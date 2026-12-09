import Foundation

@main
struct ParserChecks {
    static func main() throws {
        let fixturePath = CommandLine.arguments.dropFirst().first ?? "Tests/sample-usage.json"
        let fixture = try Data(contentsOf: URL(fileURLWithPath: fixturePath))
        let decoder = JSONDecoder()
        let sample = try decoder.decode(UsagePayload.self, from: fixture)
        precondition(sample.updated == "12/9 18:55")
        precondition(sample.rows.map(\.name) == ["Muse", "Codex", "Pool"])
        precondition(sample.rows.map(\.left) == [78, 91, 100])
        precondition(sample.rows[0].resetText == "Reset 12/15 21:57")
        precondition(sample.rows[2].note == "Pool OK (326 models)")

        let numeric = Data("""
        {"updated":"12/9 18:55","claude_left":78,"codex_left":91,
         "services":[{"name":"Muse","left":78.5,"reset":null},
                     {"name":"Codex","left":null},{"name":"Pool","left":0}]}
        """.utf8)
        let variant = try decoder.decode(UsagePayload.self, from: numeric)
        precondition(variant.rows.map(\.left) == [78.5, nil, 0])
        precondition(variant.rows[0].resetText == nil)

        let flat = Data("""
        {"updated":"12/9 18:55","claude_left":78,"claude_reset":"12/15 21:57",
         "claude_extra_left":75,"codex_left":null,"pool_status":"DOWN","pool_text":"Pool DOWN"}
        """.utf8)
        let fallback = try decoder.decode(UsagePayload.self, from: flat)
        precondition(fallback.rows.map(\.left) == [78, nil, 0])
        precondition(fallback.rows[2].note == "Pool DOWN")

        let flatStrings = Data("""
        {"updated":"12/9 18:55","claude_left":"78.5","codex_left":" 91 ","pool_status":"OK"}
        """.utf8)
        let strings = try decoder.decode(UsagePayload.self, from: flatStrings)
        precondition(strings.rows.map(\.left) == [78.5, 91, 100])

        let malformedServices = Data("""
        {"updated":"12/9 18:55","claude_left":78,"codex_left":"91","pool_status":"DOWN",
         "services":[{"name":"Muse","left":10},{"name":"Codex","left":{}}]}
        """.utf8)
        let recovered = try decoder.decode(UsagePayload.self, from: malformedServices)
        precondition(recovered.rows.map(\.left) == [78, 91, 0])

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

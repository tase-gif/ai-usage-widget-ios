import Foundation

struct UsageReading {
    let payload: UsagePayload
    let fetchedAt: Date
}

enum UsageService {
    static let sourceURL = URL(string: "https://drive.google.com/uc?export=download&id=1acQn8ToYKEuA4Ef1znuCQh_tzqE5OCpi")!
    static let emptyMessage = "No data yet — open app to fetch"

    private static let cacheKey = "lastSuccessfulUsage"
    private static let groupID = "group.com.tase.aiusagewidget"

    private struct Cache: Codable {
        let data: Data
        let fetchedAt: Date
    }

    private static var defaults: UserDefaults {
        if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil,
           let shared = UserDefaults(suiteName: groupID) {
            return shared
        }
        return .standard
    }

    static func cached() -> UsageReading? {
        guard let stored = defaults.data(forKey: cacheKey),
              let cache = try? JSONDecoder().decode(Cache.self, from: stored),
              let payload = try? JSONDecoder().decode(UsagePayload.self, from: cache.data)
        else { return nil }
        return UsageReading(payload: payload, fetchedAt: cache.fetchedAt)
    }

    static func fetch() async -> UsageReading? {
        do {
            let request = URLRequest(url: sourceURL, cachePolicy: .reloadIgnoringLocalCacheData,
                                     timeoutInterval: 15)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
            else { return cached() }
            let payload = try JSONDecoder().decode(UsagePayload.self, from: data)
            let fetchedAt = Date()
            let cache = Cache(data: data, fetchedAt: fetchedAt)
            defaults.set(try JSONEncoder().encode(cache), forKey: cacheKey)
            return UsageReading(payload: payload, fetchedAt: fetchedAt)
        } catch {
            return cached()
        }
    }
}

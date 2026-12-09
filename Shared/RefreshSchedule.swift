import Foundation

func nextRefreshDate(from now: Date) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
    let scheduled = [7, 13, 19].compactMap { hour in
        calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: 10, second: 0),
                          matchingPolicy: .nextTime)
    }.min()
    let maximum = now.addingTimeInterval(3 * 60 * 60)
    let minimum = now.addingTimeInterval(30 * 60)
    return max(minimum, min(scheduled ?? maximum, maximum))
}

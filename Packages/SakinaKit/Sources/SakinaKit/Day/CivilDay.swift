import Foundation

public struct CivilDay: Hashable, Comparable, Sendable {
    public let id: String

    init(id: String) {
        self.id = id
    }

    public init(of date: Date, in calendar: Calendar) {
        let parts = calendar.gregorian.dateComponents([.year, .month, .day], from: date)
        id = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    public static func < (lhs: CivilDay, rhs: CivilDay) -> Bool {
        lhs.id < rhs.id
    }

    public func adding(_ days: Int) -> CivilDay {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return CivilDay(of: start(in: calendar).addingTimeInterval(TimeInterval(days) * 86400), in: calendar)
    }

    public func start(in calendar: Calendar) -> Date {
        date(atMinute: 0, in: calendar)
    }

    func date(atMinute minute: Int, in calendar: Calendar) -> Date {
        let parts = id.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return .distantPast }
        return calendar.gregorian.date(from: DateComponents(
            year: parts[0], month: parts[1], day: parts[2], hour: minute / 60, minute: minute % 60
        )) ?? .distantPast
    }
}

extension Calendar {
    var gregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

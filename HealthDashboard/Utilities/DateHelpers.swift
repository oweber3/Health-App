import Foundation

extension Date {
    // Start of today (midnight)
    static var startOfToday: Date {
        Calendar.current.startOfDay(for: Date())
    }

    // Start of yesterday
    static var startOfYesterday: Date {
        Calendar.current.date(byAdding: .day, value: -1, to: .startOfToday)!
    }

    // Start of a day N days ago
    static func daysAgo(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -n, to: .startOfToday)!
    }

    // End of a given day (23:59:59)
    func endOfDay() -> Date {
        var components = DateComponents()
        components.day = 1
        components.second = -1
        return Calendar.current.date(byAdding: components, to: Calendar.current.startOfDay(for: self))!
    }

    // Human-readable short date string  e.g. "Mon 6/9"
    var shortDayString: String {
        let f = DateFormatter()
        f.dateFormat = "EEE M/d"
        return f.string(from: self)
    }

    // Abbreviated weekday e.g. "Mon"
    var weekdayAbbreviation: String {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f.string(from: self)
    }

    // Short month + day e.g. "Jun 3" — used for trend-chart day labels.
    var monthDayString: String {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f.string(from: self)
    }

    // Weekday + month + day e.g. "Wed, Jun 3" — used for the selected trend day.
    var longDayString: String {
        let f = DateFormatter()
        f.dateFormat = "EEE, MMM d"
        return f.string(from: self)
    }

    // Time-only string e.g. "11:42 PM"
    var timeString: String {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f.string(from: self)
    }
}

extension TimeInterval {
    // e.g. 27000 → "7h 30m"
    var hoursAndMinutes: String {
        let totalMinutes = Int(self / 60)
        let hours   = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 { return "\(minutes)m" }
        if minutes == 0 { return "\(hours)h" }
        return "\(hours)h \(minutes)m"
    }

    var hours: Double { self / 3600 }
}

// Returns an array of the last N calendar days starting from today inclusive
func lastNDays(_ n: Int) -> [Date] {
    (0..<n).map { Date.daysAgo($0) }.reversed()
}

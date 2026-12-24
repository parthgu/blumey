import Foundation

public enum DailySeed {
    /// The local date, such as 12/23/2026 or 1/5/2027, whatever calendar and
    /// region the Mac uses. blumey.app writes it the same way, so both show the
    /// same picture.
    public static func string(for date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(day.month!)/\(day.day!)/\(day.year!)"
    }
}

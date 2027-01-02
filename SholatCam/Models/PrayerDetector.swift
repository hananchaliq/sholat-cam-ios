import Foundation

struct PrayerDetectionResult: Equatable, Sendable {
    let prayer: PrayerType
    let reason: String
}

enum PrayerDetector {
    private static let hariIndonesia = [
        "Minggu", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu"
    ]

    private static let shortDaysIndonesia = [
        "Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"
    ]

    static func detectPrayerType(for date: Date, calendar: Calendar = .current) -> PrayerDetectionResult {
        let comps = calendar.dateComponents([.hour, .minute, .weekday], from: date)
        let minutes = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        // Calendar.weekday: 1 = Sunday ... 6 = Friday
        let isFriday = comps.weekday == 6

        if minutes >= 60 && minutes < 210 {
            return PrayerDetectionResult(prayer: .tahajud, reason: "Rentang waktu 01:00 – 03:29")
        }
        if minutes >= 210 && minutes < 360 {
            return PrayerDetectionResult(prayer: .subuh, reason: "Rentang waktu 03:30 – 05:59")
        }
        if minutes >= 360 && minutes < 675 {
            return PrayerDetectionResult(prayer: .dhuha, reason: "Rentang waktu 06:00 – 11:14")
        }
        if minutes >= 675 && minutes < 890 {
            if isFriday && minutes >= 690 && minutes <= 810 {
                return PrayerDetectionResult(
                    prayer: .shalatJumat,
                    reason: "Hari Jumat rentang 11:30 – 13:30"
                )
            }
            return PrayerDetectionResult(prayer: .dzuhur, reason: "Rentang waktu 11:15 – 14:49")
        }
        if minutes >= 890 && minutes < 1065 {
            return PrayerDetectionResult(prayer: .ashar, reason: "Rentang waktu 14:50 – 17:44")
        }
        if minutes >= 1065 && minutes < 1140 {
            return PrayerDetectionResult(prayer: .maghrib, reason: "Rentang waktu 17:45 – 18:59")
        }
        return PrayerDetectionResult(prayer: .isya, reason: "Rentang waktu 19:00 – 00:59")
    }

    static func formatDateInput(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }

    static func formatTimeInput(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    static func parseYMD(_ ymd: String, calendar: Calendar = .current) -> Date {
        let parts = ymd.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]) else {
            return Date()
        }
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        return calendar.date(from: comps) ?? Date()
    }

    static func shiftDate(_ ymd: String, byDays delta: Int, calendar: Calendar = .current) -> String {
        let base = parseYMD(ymd, calendar: calendar)
        let shifted = calendar.date(byAdding: .day, value: delta, to: base) ?? base
        return formatDateInput(shifted, calendar: calendar)
    }

    static func weekDates(around ymd: String, calendar: Calendar = .current) -> [String] {
        let anchor = parseYMD(ymd, calendar: calendar)
        // Weekday: 1 = Sun, 2 = Mon ... 7 = Sat
        let weekday = calendar.component(.weekday, from: anchor)
        let diffToMonday = weekday == 1 ? -6 : 2 - weekday
        let monday = calendar.date(byAdding: .day, value: diffToMonday, to: anchor) ?? anchor
        return (0..<7).compactMap { offset in
            guard let dt = calendar.date(byAdding: .day, value: offset, to: monday) else { return nil }
            return formatDateInput(dt, calendar: calendar)
        }
    }

    static func shortDayName(for ymd: String, calendar: Calendar = .current) -> String {
        let dt = parseYMD(ymd, calendar: calendar)
        let idx = max(0, min(6, calendar.component(.weekday, from: dt) - 1))
        return shortDaysIndonesia[idx]
    }

    static func dayNumber(for ymd: String, calendar: Calendar = .current) -> Int {
        calendar.component(.day, from: parseYMD(ymd, calendar: calendar))
    }

    private static let formatterLock = NSLock()

    private static let readableDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "EEEE, d MMMM yyyy"
        return f
    }()

    private static let monthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "MMMM yyyy"
        return f
    }()

    static func formatReadableIndonesianDate(_ ymd: String, calendar: Calendar = .current) -> String {
        let dt = parseYMD(ymd, calendar: calendar)
        formatterLock.lock()
        defer { formatterLock.unlock() }
        readableDateFormatter.calendar = calendar
        return readableDateFormatter.string(from: dt)
    }

    static func formatMonthYear(_ ymd: String, calendar: Calendar = .current) -> String {
        let dt = parseYMD(ymd, calendar: calendar)
        formatterLock.lock()
        defer { formatterLock.unlock() }
        monthYearFormatter.calendar = calendar
        return monthYearFormatter.string(from: dt)
    }

    static func formatGMTOffset(for date: Date, timeZone: TimeZone = .current) -> String {
        let offsetSeconds = timeZone.secondsFromGMT(for: date)
        let sign = offsetSeconds >= 0 ? "+" : "-"
        let absMinutes = abs(offsetSeconds) / 60
        let hours = absMinutes / 60
        let mins = absMinutes % 60
        return String(format: "GMT%@%02d.%02d", sign, hours, mins)
    }

    /// Formats timestamp like "Selasa, 08/12/2026 09:20 GMT+07.00" matching GPS Map Camera.
    static func formatWatermarkTimestamp(
        _ date: Date,
        calendar: Calendar = .current,
        timeZone: TimeZone = .current
    ) -> String {
        var cal = calendar
        cal.timeZone = timeZone
        let c = cal.dateComponents([.weekday, .day, .month, .year, .hour, .minute], from: date)
        let weekdayIdx = max(0, min(6, (c.weekday ?? 1) - 1))
        let hari = hariIndonesia[weekdayIdx]
        let tgl = String(format: "%02d/%02d/%04d", c.day ?? 1, c.month ?? 1, c.year ?? 2026)
        let jam = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        return "\(hari), \(tgl) \(jam) \(formatGMTOffset(for: date, timeZone: timeZone))"
    }

    static func scheduledPrayers(for ymd: String, calendar: Calendar = .current) -> [ScheduledPrayerItem] {
        let dt = parseYMD(ymd, calendar: calendar)
        let isFriday = calendar.component(.weekday, from: dt) == 6

        return [
            ScheduledPrayerItem(prayer: .subuh, label: "Subuh", isWajib: true),
            ScheduledPrayerItem(prayer: .dhuha, label: "Dhuha", isWajib: false),
            isFriday
                ? ScheduledPrayerItem(prayer: .shalatJumat, label: "Shalat Jum'at", isWajib: true)
                : ScheduledPrayerItem(prayer: .dzuhur, label: "Dzuhur", isWajib: true),
            ScheduledPrayerItem(prayer: .ashar, label: "Ashar", isWajib: true),
            ScheduledPrayerItem(prayer: .maghrib, label: "Maghrib", isWajib: true),
            ScheduledPrayerItem(prayer: .ngajiBersama, label: "Mengaji", isWajib: false),
            ScheduledPrayerItem(prayer: .isya, label: "Isya", isWajib: true),
            ScheduledPrayerItem(prayer: .tahajud, label: "Tahajjud", isWajib: false)
        ]
    }

    /// Checks whether a prayer is recorded in Google Docs history (treating Friday Jum'at <-> Dzuhur as equivalent)
    static func recordFor(
        prayer: PrayerType,
        on ymd: String,
        in history: PrayerHistoryMap
    ) -> PrayerHistoryEntry? {
        guard let day = history[ymd] else { return nil }
        if let exact = day[prayer.rawValue] { return exact }
        if prayer == .shalatJumat, let dz = day[PrayerType.dzuhur.rawValue] { return dz }
        if prayer == .dzuhur, let jm = day[PrayerType.shalatJumat.rawValue] { return jm }
        return nil
    }

    /// Sorts batch items strictly oldest date -> newest date (then time ascending), and annotates duplicates & Docs hits
    static func annotateAndSortBatch(
        _ items: [BatchPhotoItem],
        against history: PrayerHistoryMap
    ) -> [BatchPhotoItem] {
        let sorted = items.sorted { lhs, rhs in
            if lhs.tanggal != rhs.tanggal { return lhs.tanggal < rhs.tanggal }
            if lhs.waktu != rhs.waktu { return lhs.waktu < rhs.waktu }
            return lhs.photo.capturedAt < rhs.photo.capturedAt
        }

        var seenKeys = Set<String>()
        return sorted.map { item in
            var copy = item
            let canonical = item.jenisIbadah.canonicalDocsKey
            let dedupKey = "\(item.tanggal)|\(canonical.rawValue)"
            let existsInDocs = recordFor(prayer: canonical, on: item.tanggal, in: history) != nil
            let isDup = seenKeys.contains(dedupKey)
            if !isDup {
                seenKeys.insert(dedupKey)
            }
            copy.alreadySubmitted = existsInDocs || item.sent
            copy.isDuplicate = isDup
            return copy
        }
    }
}

import Foundation

struct HeatmapDayCell: Identifiable, Equatable, Sendable {
    var id: String { date }
    let date: String
    let dayNum: Int
    let monthShort: String
    let wajibDone: Int
    let sunnahDone: Int
    let totalDone: Int
    let isToday: Bool
    /// 0...4 intensity scale matching 0/5 to 5/5 wajib
    let intensity: Int
}

struct IbadahAnalyticsSummary: Equatable, Sendable {
    let cells: [HeatmapDayCell]
    let totalDays: Int
    let perfectDays: Int
    let currentStreak: Int
    let longestStreak: Int
    let totalWajibDone: Int
    let totalWajibPossible: Int
    let totalSunnahDone: Int
    let completionPct: Int
}

enum IbadahAnalytics {
    static let wajibTracked: [PrayerType] = [.subuh, .dzuhur, .ashar, .maghrib, .isya]
    static let sunnahTracked: [PrayerType] = [.dhuha, .ngajiBersama, .tahajud]
    private static let monthShortID = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"]

    static func resolveJournalStartYMD(for now: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: now)
        let year = comps.year ?? 2026
        let month = comps.month ?? 11
        let day = comps.day ?? 6
        let startYear = (month > 11 || (month == 11 && day >= 6)) ? year : (year - 1)
        return String(format: "%04d-11-06", startYear)
    }

    static func compute(
        history: PrayerHistoryMap,
        now: Date = Date(),
        startYMD: String? = nil,
        calendar: Calendar = .current
    ) -> IbadahAnalyticsSummary {
        let todayYMD = PrayerDetector.formatDateInput(now, calendar: calendar)
        let resolvedStart = startYMD ?? resolveJournalStartYMD(for: now, calendar: calendar)
        let startDate = PrayerDetector.parseYMD(resolvedStart, calendar: calendar)
        let endDate = PrayerDetector.parseYMD(todayYMD, calendar: calendar)
        let effectiveStart = startDate <= endDate ? startDate : endDate

        var cells: [HeatmapDayCell] = []
        var cursor = effectiveStart
        var totalWajibDone = 0
        var totalSunnahDone = 0
        var perfectDays = 0

        while cursor <= endDate && cells.count < 400 {
            let ymd = PrayerDetector.formatDateInput(cursor, calendar: calendar)
            let wajibDone = wajibTracked.reduce(0) { sum, prayer in
                sum + (PrayerDetector.recordFor(prayer: prayer, on: ymd, in: history) != nil ? 1 : 0)
            }
            let sunnahDone = sunnahTracked.reduce(0) { sum, prayer in
                sum + (PrayerDetector.recordFor(prayer: prayer, on: ymd, in: history) != nil ? 1 : 0)
            }

            totalWajibDone += wajibDone
            totalSunnahDone += sunnahDone
            if wajibDone >= 5 { perfectDays += 1 }

            let comps = calendar.dateComponents([.day, .month], from: cursor)
            let monthIdx = max(0, min(11, (comps.month ?? 1) - 1))

            cells.append(
                HeatmapDayCell(
                    date: ymd,
                    dayNum: comps.day ?? 1,
                    monthShort: monthShortID[monthIdx],
                    wajibDone: wajibDone,
                    sunnahDone: sunnahDone,
                    totalDone: wajibDone + sunnahDone,
                    isToday: ymd == todayYMD,
                    intensity: intensityLevel(for: wajibDone)
                )
            )

            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = nextDay
        }

        var longestStreak = 0
        var running = 0
        for cell in cells {
            if cell.wajibDone >= 5 {
                running += 1
                longestStreak = max(longestStreak, running)
            } else {
                running = 0
            }
        }

        var currentStreak = 0
        if !cells.isEmpty {
            var idx = cells.count - 1
            if cells[idx].isToday && cells[idx].wajibDone < 5 {
                idx -= 1
            }
            while idx >= 0 && cells[idx].wajibDone >= 5 {
                currentStreak += 1
                idx -= 1
            }
        }

        let totalDays = cells.count
        let totalWajibPossible = totalDays * 5
        let completionPct = totalWajibPossible > 0
            ? Int((Double(totalWajibDone) / Double(totalWajibPossible) * 100.0).rounded())
            : 0

        return IbadahAnalyticsSummary(
            cells: cells,
            totalDays: totalDays,
            perfectDays: perfectDays,
            currentStreak: currentStreak,
            longestStreak: longestStreak,
            totalWajibDone: totalWajibDone,
            totalWajibPossible: totalWajibPossible,
            totalSunnahDone: totalSunnahDone,
            completionPct: completionPct
        )
    }

    private static func intensityLevel(for wajibDone: Int) -> Int {
        switch wajibDone {
        case ...0: return 0
        case 1: return 1
        case 2...3: return 2
        case 4: return 3
        default: return 4
        }
    }
}

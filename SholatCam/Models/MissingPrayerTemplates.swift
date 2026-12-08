import Foundation

enum MissingPrayerFilter: String, CaseIterable, Identifiable, Sendable {
    case all = "ALL"
    case subuh = "SUBUH"
    case dzuhur = "DZUHUR"
    case ashar = "ASHAR"
    case maghrib = "MAGHRIB"
    case isya = "ISYA"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "Semua"
        case .subuh: return "Subuh"
        case .dzuhur: return "Dhuhur"
        case .ashar: return "Ashar"
        case .maghrib: return "Magrib"
        case .isya: return "Isya"
        }
    }

    var canonicalPrayer: PrayerType? {
        switch self {
        case .all: return nil
        case .subuh: return .subuh
        case .dzuhur: return .dzuhur
        case .ashar: return .ashar
        case .maghrib: return .maghrib
        case .isya: return .isya
        }
    }
}

enum MissingPrayerOrder: String, Sendable {
    case newest
    case oldest
}

struct MissingPrayerSlot: Identifiable, Equatable, Sendable {
    let id: String
    let tanggal: String
    let canonicalPrayer: PrayerType
    let prayer: PrayerType
    let label: String
    let docsTab: String
    let suggestedTime: String
    let shortDateLabel: String
    let isToday: Bool
}

enum MissingPrayerTemplates {
    private static let wajibOrder: [PrayerType] = [
        .subuh, .dzuhur, .ashar, .maghrib, .isya
    ]

    private static let shortDays = ["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"]
    private static let shortMonths = [
        "Jan", "Feb", "Mar", "Apr", "Mei", "Jun",
        "Jul", "Agu", "Sep", "Okt", "Nov", "Des"
    ]

    private struct SafeWindow {
        let minMinutes: Int
        let maxMinutes: Int
        let offsetMinutes: Int
    }

    private static func safeWindow(for prayer: PrayerType) -> SafeWindow {
        switch prayer {
        case .subuh:
            return SafeWindow(minMinutes: 4 * 60 + 20, maxMinutes: 5 * 60 + 45, offsetMinutes: 15)
        case .dzuhur:
            return SafeWindow(minMinutes: 11 * 60 + 30, maxMinutes: 14 * 60 + 30, offsetMinutes: 15)
        case .shalatJumat:
            return SafeWindow(minMinutes: 11 * 60 + 45, maxMinutes: 13 * 60 + 15, offsetMinutes: 25)
        case .ashar:
            return SafeWindow(minMinutes: 15 * 60, maxMinutes: 17 * 60 + 20, offsetMinutes: 15)
        case .maghrib:
            return SafeWindow(minMinutes: 17 * 60 + 50, maxMinutes: 18 * 60 + 45, offsetMinutes: 10)
        case .isya:
            return SafeWindow(minMinutes: 19 * 60 + 5, maxMinutes: 22 * 60 + 30, offsetMinutes: 15)
        default:
            return SafeWindow(minMinutes: 11 * 60 + 30, maxMinutes: 14 * 60 + 30, offsetMinutes: 15)
        }
    }

    private static func parseHHMM(_ raw: String) -> Int? {
        let parts = raw.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":")
        guard parts.count >= 2,
              let h = Int(parts[0]),
              let m = Int(parts[1]),
              (0...23).contains(h),
              (0...59).contains(m) else {
            return nil
        }
        return h * 60 + m
    }

    private static func formatMinutes(_ total: Int) -> String {
        let clamped = max(0, min(23 * 60 + 59, total))
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }

    private static func scheduledStartMinutes(
        for canonical: PrayerType,
        dailyTimes: DailyPrayerTimes
    ) -> Int {
        parseHHMM(dailyTimes.time(for: canonical))
            ?? parseHHMM(DailyPrayerTimes.fallback.time(for: canonical))
            ?? 0
    }

    /// Resolves the recurring journal start date: 6 November of the active cycle.
    static func resolveStartDate(for now: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: now)
        let year = comps.year ?? 2026
        let month = comps.month ?? 11
        let day = comps.day ?? 6
        let startYear = (month > 11 || (month == 11 && day >= 6)) ? year : year - 1
        return String(format: "%04d-11-06", startYear)
    }

    /// Generates a realistic HH:MM time guaranteed to round-trip cleanly through PrayerDetector.detectPrayerType().
    static func suggestPrayerTime(
        for prayer: PrayerType,
        dailyTimes: DailyPrayerTimes,
        isToday: Bool = false,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        let canonical = prayer.canonicalDocsKey
        let win = safeWindow(for: prayer)
        let baseMin = scheduledStartMinutes(for: canonical, dailyTimes: dailyTimes)
        var targetMin = max(win.minMinutes, min(win.maxMinutes, baseMin + win.offsetMinutes))

        if isToday {
            let comps = calendar.dateComponents([.hour, .minute], from: now)
            let nowMin = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            if nowMin < targetMin {
                targetMin = max(win.minMinutes, min(win.maxMinutes, nowMin))
            }
        }

        return formatMinutes(targetMin)
    }

    /// Determines which of the 5 Wajib prayer windows is currently active at `now`.
    static func currentActiveWajibPrayer(
        for now: Date,
        dailyTimes: DailyPrayerTimes,
        calendar: Calendar = .current
    ) -> PrayerType {
        let comps = calendar.dateComponents([.hour, .minute], from: now)
        let nowMin = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        let subuh = scheduledStartMinutes(for: .subuh, dailyTimes: dailyTimes)
        let dzuhur = scheduledStartMinutes(for: .dzuhur, dailyTimes: dailyTimes)
        let ashar = scheduledStartMinutes(for: .ashar, dailyTimes: dailyTimes)
        let maghrib = scheduledStartMinutes(for: .maghrib, dailyTimes: dailyTimes)
        let isya = scheduledStartMinutes(for: .isya, dailyTimes: dailyTimes)

        if nowMin >= isya || nowMin < subuh { return .isya }
        if nowMin >= maghrib { return .maghrib }
        if nowMin >= ashar { return .ashar }
        if nowMin >= dzuhur { return .dzuhur }
        return .subuh
    }

    static func computeMissingSlots(
        history: PrayerHistoryMap,
        now: Date,
        dailyTimes: DailyPrayerTimes,
        startDate: String? = nil,
        order: MissingPrayerOrder = .newest,
        calendar: Calendar = .current
    ) -> [MissingPrayerSlot] {
        let todayYMD = PrayerDetector.formatDateInput(now, calendar: calendar)
        let startYMD = startDate ?? resolveStartDate(for: now, calendar: calendar)
        let startDay = calendar.startOfDay(for: PrayerDetector.parseYMD(startYMD, calendar: calendar))
        let endDay = calendar.startOfDay(for: PrayerDetector.parseYMD(todayYMD, calendar: calendar))
        guard startDay <= endDay else { return [] }

        let nowComps = calendar.dateComponents([.hour, .minute], from: now)
        let nowMin = (nowComps.hour ?? 0) * 60 + (nowComps.minute ?? 0)

        // Pre-parse scheduled adzan start minutes & non-today suggested times once outside loop
        var startMinutesMap: [PrayerType: Int] = [:]
        var nonTodaySuggestedMap: [PrayerType: String] = [:]
        for canonical in wajibOrder {
            startMinutesMap[canonical] = scheduledStartMinutes(for: canonical, dailyTimes: dailyTimes)
            nonTodaySuggestedMap[canonical] = suggestPrayerTime(
                for: canonical,
                dailyTimes: dailyTimes,
                isToday: false,
                now: now,
                calendar: calendar
            )
        }
        nonTodaySuggestedMap[.shalatJumat] = suggestPrayerTime(
            for: .shalatJumat,
            dailyTimes: dailyTimes,
            isToday: false,
            now: now,
            calendar: calendar
        )

        var slots: [MissingPrayerSlot] = []
        var cursor = startDay
        var guardDays = 0

        while cursor <= endDay && guardDays < 400 {
            guardDays += 1
            let ymd = PrayerDetector.formatDateInput(cursor, calendar: calendar)
            let isToday = (ymd == todayYMD)
            let weekday = calendar.component(.weekday, from: cursor)
            let isFriday = (weekday == 6)

            let dayIdx = max(0, min(6, weekday - 1))
            let dayNum = calendar.component(.day, from: cursor)
            let monthIdx = max(0, min(11, calendar.component(.month, from: cursor) - 1))
            let shortDateLabel = String(format: "%@, %02d %@", shortDays[dayIdx], dayNum, shortMonths[monthIdx])

            for canonical in wajibOrder {
                let prayer: PrayerType = (canonical == .dzuhur && isFriday) ? .shalatJumat : canonical

                if isToday {
                    let startMin = startMinutesMap[canonical] ?? 0
                    if nowMin < startMin { continue }
                }

                if PrayerDetector.recordFor(prayer: prayer, on: ymd, in: history) != nil {
                    continue
                }

                let label = prayer == .shalatJumat ? "Jum'at" : canonical.shortLabel
                let suggestedTime = isToday
                    ? suggestPrayerTime(
                        for: prayer,
                        dailyTimes: dailyTimes,
                        isToday: true,
                        now: now,
                        calendar: calendar
                    )
                    : (nonTodaySuggestedMap[prayer] ?? "12:00")

                slots.append(
                    MissingPrayerSlot(
                        id: "\(ymd)|\(canonical.rawValue)",
                        tanggal: ymd,
                        canonicalPrayer: canonical,
                        prayer: prayer,
                        label: label,
                        docsTab: canonical.docsTabName,
                        suggestedTime: suggestedTime,
                        shortDateLabel: shortDateLabel,
                        isToday: isToday
                    )
                )
            }

            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = nextDay
        }

        return order == .newest ? slots.reversed() : slots
    }

    static func countByFilter(_ slots: [MissingPrayerSlot]) -> [MissingPrayerFilter: Int] {
        var counts: [MissingPrayerFilter: Int] = [
            .all: slots.count,
            .subuh: 0,
            .dzuhur: 0,
            .ashar: 0,
            .maghrib: 0,
            .isya: 0
        ]
        for slot in slots {
            switch slot.canonicalPrayer {
            case .subuh: counts[.subuh, default: 0] += 1
            case .dzuhur, .shalatJumat: counts[.dzuhur, default: 0] += 1
            case .ashar: counts[.ashar, default: 0] += 1
            case .maghrib: counts[.maghrib, default: 0] += 1
            case .isya: counts[.isya, default: 0] += 1
            default: break
            }
        }
        return counts
    }

    static func resolveDefaultFilter(
        for now: Date,
        dailyTimes: DailyPrayerTimes,
        slots: [MissingPrayerSlot],
        calendar: Calendar = .current
    ) -> MissingPrayerFilter {
        let active = currentActiveWajibPrayer(for: now, dailyTimes: dailyTimes, calendar: calendar)
        if slots.contains(where: { $0.canonicalPrayer == active }) {
            switch active {
            case .subuh: return .subuh
            case .dzuhur, .shalatJumat: return .dzuhur
            case .ashar: return .ashar
            case .maghrib: return .maghrib
            case .isya: return .isya
            default: return .all
            }
        }
        return .all
    }
}

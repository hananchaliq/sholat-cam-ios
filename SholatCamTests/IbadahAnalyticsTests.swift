import XCTest
@testable import SholatCam

final class IbadahAnalyticsTests: XCTestCase {
    private func fullDayRecords() -> [String: PrayerHistoryEntry] {
        [
            PrayerType.subuh.rawValue: PrayerHistoryEntry(sentAt: "2026-11-06T04:40:00Z", waktu: "04:40", source: "auto", tabTitle: "SUBUH"),
            PrayerType.dzuhur.rawValue: PrayerHistoryEntry(sentAt: "2026-11-06T12:10:00Z", waktu: "12:10", source: "auto", tabTitle: "DHUHUR&JUMAT"),
            PrayerType.ashar.rawValue: PrayerHistoryEntry(sentAt: "2026-11-06T15:25:00Z", waktu: "15:25", source: "auto", tabTitle: "ASHAR"),
            PrayerType.maghrib.rawValue: PrayerHistoryEntry(sentAt: "2026-11-06T18:05:00Z", waktu: "18:05", source: "auto", tabTitle: "MAGRIB"),
            PrayerType.isya.rawValue: PrayerHistoryEntry(sentAt: "2026-11-06T19:20:00Z", waktu: "19:20", source: "auto", tabTitle: "ISYA")
        ]
    }

    func testComputeHeatmapStreaksAndCompletion() {
        let history: PrayerHistoryMap = [
            "2026-11-06": fullDayRecords(),
            "2026-11-07": [
                PrayerType.subuh.rawValue: PrayerHistoryEntry(sentAt: "2026-11-07T04:40:00Z", waktu: "04:40", source: "auto", tabTitle: "SUBUH"),
                PrayerType.dzuhur.rawValue: PrayerHistoryEntry(sentAt: "2026-11-07T12:10:00Z", waktu: "12:10", source: "auto", tabTitle: "DHUHUR&JUMAT")
            ],
            "2026-11-08": fullDayRecords(),
            "2026-11-09": fullDayRecords(),
            "2026-11-10": [
                PrayerType.subuh.rawValue: PrayerHistoryEntry(sentAt: "2026-11-10T04:40:00Z", waktu: "04:40", source: "auto", tabTitle: "SUBUH"),
                PrayerType.dhuha.rawValue: PrayerHistoryEntry(sentAt: "2026-11-10T08:15:00Z", waktu: "08:15", source: "auto", tabTitle: "DHUHA")
            ]
        ]

        let now = PrayerDetector.parseYMD("2026-11-10")
        let summary = IbadahAnalytics.compute(history: history, now: now, startYMD: "2026-11-06")

        XCTAssertEqual(summary.totalDays, 5)
        XCTAssertEqual(summary.perfectDays, 3)
        XCTAssertEqual(summary.longestStreak, 2)
        XCTAssertEqual(summary.currentStreak, 2)
        XCTAssertEqual(summary.totalWajibDone, 18)
        XCTAssertEqual(summary.totalSunnahDone, 1)
        XCTAssertEqual(summary.completionPct, 72)
        XCTAssertEqual(summary.cells.first?.intensity, 4)
        XCTAssertEqual(summary.cells.last?.isToday, true)
    }

    func testResolveJournalStartRollsOverForNewYear() {
        let janDate = PrayerDetector.parseYMD("2027-01-15")
        XCTAssertEqual(IbadahAnalytics.resolveJournalStartYMD(for: janDate), "2026-11-06")

        let decDate = PrayerDetector.parseYMD("2026-12-16")
        XCTAssertEqual(IbadahAnalytics.resolveJournalStartYMD(for: decDate), "2026-11-06")
    }
}

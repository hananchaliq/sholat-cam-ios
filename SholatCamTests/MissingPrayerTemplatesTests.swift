import XCTest
@testable import SholatCam

final class MissingPrayerTemplatesTests: XCTestCase {
    private var fixedCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        return cal
    }

    private func makeDate(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        comps.hour = h
        comps.minute = min
        return fixedCalendar.date(from: comps)!
    }

    func testResolveStartDateNov6Cycle() {
        XCTAssertEqual(
            MissingPrayerTemplates.resolveStartDate(for: makeDate(2026, 12, 8, 12, 15), calendar: fixedCalendar),
            "2026-11-06"
        )
        XCTAssertEqual(
            MissingPrayerTemplates.resolveStartDate(for: makeDate(2026, 11, 6, 5, 0), calendar: fixedCalendar),
            "2026-11-06"
        )
        XCTAssertEqual(
            MissingPrayerTemplates.resolveStartDate(for: makeDate(2027, 1, 15, 9, 0), calendar: fixedCalendar),
            "2026-11-06"
        )
        XCTAssertEqual(
            MissingPrayerTemplates.resolveStartDate(for: makeDate(2026, 11, 5, 20, 0), calendar: fixedCalendar),
            "2025-11-06"
        )
    }

    func testSuggestedTimesRoundTripThroughPrayerDetector() {
        let thursday = makeDate(2026, 12, 3)
        let friday = makeDate(2026, 12, 4)

        let cases: [(PrayerType, Date)] = [
            (.subuh, thursday),
            (.dzuhur, thursday),
            (.shalatJumat, friday),
            (.ashar, thursday),
            (.maghrib, thursday),
            (.isya, thursday)
        ]

        for (prayer, base) in cases {
            let hhmm = MissingPrayerTemplates.suggestPrayerTime(
                for: prayer,
                dailyTimes: .fallback,
                calendar: fixedCalendar
            )
            let parts = hhmm.split(separator: ":")
            let h = Int(parts[0])!
            let m = Int(parts[1])!
            var c = fixedCalendar.dateComponents([.year, .month, .day], from: base)
            c.hour = h
            c.minute = m
            let dt = fixedCalendar.date(from: c)!
            XCTAssertEqual(
                PrayerDetector.detectPrayerType(for: dt, calendar: fixedCalendar).prayer,
                prayer,
                "Expected \(hhmm) to round-trip back to \(prayer.rawValue)"
            )
        }
    }

    func testComputeMissingSlotsExcludesFutureTodayAndRespectsFridayEquivalence() {
        let now = makeDate(2026, 12, 8, 12, 15)
        let history: PrayerHistoryMap = [
            "2026-12-04": [
                PrayerType.subuh.rawValue: PrayerHistoryEntry(sentAt: "2026-12-04", waktu: "04:35", source: "auto", tabTitle: "SUBUH"),
                PrayerType.dzuhur.rawValue: PrayerHistoryEntry(sentAt: "2026-12-04", waktu: "12:10", source: "auto", tabTitle: "DHUHUR&JUMAT"),
                PrayerType.ashar.rawValue: PrayerHistoryEntry(sentAt: "2026-12-04", waktu: "15:25", source: "auto", tabTitle: "ASHAR"),
                PrayerType.maghrib.rawValue: PrayerHistoryEntry(sentAt: "2026-12-04", waktu: "18:05", source: "auto", tabTitle: "MAGRIB"),
                PrayerType.isya.rawValue: PrayerHistoryEntry(sentAt: "2026-12-04", waktu: "19:20", source: "auto", tabTitle: "ISYA")
            ],
            "2026-12-08": [
                PrayerType.subuh.rawValue: PrayerHistoryEntry(sentAt: "2026-12-08", waktu: "04:38", source: "auto", tabTitle: "SUBUH")
            ]
        ]

        let slots = MissingPrayerTemplates.computeMissingSlots(
            history: history,
            now: now,
            dailyTimes: .fallback,
            startDate: "2026-12-04",
            calendar: fixedCalendar
        )

        XCTAssertTrue(slots.filter { $0.tanggal == "2026-12-04" }.isEmpty)
        let todaySlots = slots.filter { $0.tanggal == "2026-12-08" }
        XCTAssertEqual(todaySlots.count, 1)
        XCTAssertEqual(todaySlots.first?.canonicalPrayer, .dzuhur)
        XCTAssertEqual(slots.count, 16)
    }

    func testDefaultFilterAutoFocusesCurrentActivePrayerWindow() {
        let dhuhurNow = makeDate(2026, 12, 8, 12, 10)
        let slots = MissingPrayerTemplates.computeMissingSlots(
            history: [:],
            now: dhuhurNow,
            dailyTimes: .fallback,
            startDate: "2026-12-07",
            calendar: fixedCalendar
        )
        XCTAssertEqual(
            MissingPrayerTemplates.resolveDefaultFilter(
                for: dhuhurNow,
                dailyTimes: .fallback,
                slots: slots,
                calendar: fixedCalendar
            ),
            .dzuhur
        )

        let counts = MissingPrayerTemplates.countByFilter(slots)
        XCTAssertEqual(counts[.dzuhur], 2)
        XCTAssertEqual(counts[.subuh], 2)
        XCTAssertEqual(counts[.ashar], 1)
        XCTAssertEqual(counts[.all], 7)

        // When active window (Dzuhur) is caught up, default filter falls back to .all
        let nonDzuhurSlots = slots.filter { $0.canonicalPrayer != .dzuhur }
        XCTAssertEqual(
            MissingPrayerTemplates.resolveDefaultFilter(
                for: dhuhurNow,
                dailyTimes: .fallback,
                slots: nonDzuhurSlots,
                calendar: fixedCalendar
            ),
            .all
        )
    }

    func testOldestOrderTodayClampingAndInvalidStartGuard() {
        let earlyDhuhur = makeDate(2026, 12, 8, 11, 48)
        let clamped = MissingPrayerTemplates.suggestPrayerTime(
            for: .dzuhur,
            dailyTimes: .fallback,
            isToday: true,
            now: earlyDhuhur,
            calendar: fixedCalendar
        )
        XCTAssertEqual(clamped, "11:48")

        let oldest = MissingPrayerTemplates.computeMissingSlots(
            history: [:],
            now: earlyDhuhur,
            dailyTimes: .fallback,
            startDate: "2026-12-06",
            order: .oldest,
            calendar: fixedCalendar
        )
        XCTAssertEqual(oldest.first?.tanggal, "2026-12-06")
        XCTAssertEqual(oldest.first?.canonicalPrayer, .subuh)
        XCTAssertEqual(oldest.last?.tanggal, "2026-12-08")

        let futureStart = MissingPrayerTemplates.computeMissingSlots(
            history: [:],
            now: earlyDhuhur,
            dailyTimes: .fallback,
            startDate: "2026-12-20",
            calendar: fixedCalendar
        )
        XCTAssertTrue(futureStart.isEmpty)
    }

    @MainActor
    func testApplyLocalDeletionRemovesSymmetricJumatAndDzuhurKeys() {
        let state = AppState()
        state.history = [
            "2026-12-04": [
                PrayerType.shalatJumat.rawValue: PrayerHistoryEntry(
                    sentAt: "2026-12-04",
                    waktu: "12:15",
                    source: "auto",
                    tabTitle: "DHUHUR&JUMAT"
                )
            ]
        ]

        state.applyLocalDeletion(tanggal: "2026-12-04", prayer: .dzuhur)
        XCTAssertNil(PrayerDetector.recordFor(prayer: .shalatJumat, on: "2026-12-04", in: state.history))
        XCTAssertNil(state.history["2026-12-04"])
    }
}

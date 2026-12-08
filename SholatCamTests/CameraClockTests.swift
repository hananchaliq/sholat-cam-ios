import XCTest
@testable import SholatCam

final class CameraClockTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        return cal
    }

    func testDefaultsToSyncingWithPhoneClock() {
        XCTAssertTrue(CameraClockState.default.syncToPhone)
        XCTAssertEqual(CameraClockState.default.offsetSeconds, 0)

        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 9, minute: 15, second: 30))!
        let effective = CameraClock.effectiveTime(now: now, state: .default)
        XCTAssertEqual(effective.timeIntervalSince1970, now.timeIntervalSince1970, accuracy: 0.001)
    }

    func testCustomTimeTicksForwardInRealTime() {
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 9, minute: 15, second: 50))!
        let state = CameraClock.applyCustomTime(now: start, state: .default, timeString: "12:15", calendar: calendar)
        XCTAssertFalse(state.syncToPhone)
        XCTAssertEqual(CameraClock.formatClockWithSeconds(CameraClock.effectiveTime(now: start, state: state), calendar: calendar), "12:15:00")

        let after75s = start.addingTimeInterval(75)
        XCTAssertEqual(CameraClock.formatClockWithSeconds(CameraClock.effectiveTime(now: after75s, state: state), calendar: calendar), "12:16:15")
    }

    func testCustomDatePreservesRunningTimeAndRejectsInvalidDates() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 10, minute: 0, second: 0))!
        let withTime = CameraClock.applyCustomTime(now: now, state: .default, timeString: "15:22", calendar: calendar)
        let withDate = CameraClock.applyCustomDate(now: now, state: withTime, dateString: "2026-12-05", calendar: calendar)

        let effective = CameraClock.effectiveTime(now: now, state: withDate)
        XCTAssertEqual(PrayerDetector.formatDateInput(effective, calendar: calendar), "2026-12-05")
        XCTAssertEqual(PrayerDetector.formatTimeInput(effective, calendar: calendar), "15:22")

        // Invalid leap day and 3-digit year must be ignored
        XCTAssertEqual(CameraClock.applyCustomDate(now: now, state: withDate, dateString: "2026-02-29", calendar: calendar), withDate)
        XCTAssertEqual(CameraClock.applyCustomDate(now: now, state: withDate, dateString: "0202-12-08", calendar: calendar), withDate)
    }

    func testMidnightRolloverAndNudge() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 10, minute: 0, second: 0))!
        let nearMidnight = CameraClock.applyCustomTime(now: now, state: .default, timeString: "23:59:50", calendar: calendar)
        let rolled = CameraClock.effectiveTime(now: now.addingTimeInterval(20), state: nearMidnight)

        XCTAssertEqual(PrayerDetector.formatDateInput(rolled, calendar: calendar), "2026-12-09")
        XCTAssertEqual(CameraClock.formatClockWithSeconds(rolled, calendar: calendar), "00:00:10")

        let nudged = CameraClock.nudge(state: .default, deltaMinutes: -5)
        XCTAssertFalse(nudged.syncToPhone)
        XCTAssertEqual(
            CameraClock.formatClockWithSeconds(CameraClock.effectiveTime(now: now, state: nudged), calendar: calendar),
            "09:55:00"
        )
    }
}

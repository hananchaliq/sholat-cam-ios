import XCTest
@testable import SholatCam

final class PrayerDetectorTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        return cal
    }

    func testDetectsAllPrayerTimeWindows() {
        let tahajud = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 2, minute: 30))!
        XCTAssertEqual(PrayerDetector.detectPrayerType(for: tahajud, calendar: calendar).prayer, .tahajud)

        let subuh = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 4, minute: 45))!
        XCTAssertEqual(PrayerDetector.detectPrayerType(for: subuh, calendar: calendar).prayer, .subuh)

        let dhuha = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 8, minute: 15))!
        XCTAssertEqual(PrayerDetector.detectPrayerType(for: dhuha, calendar: calendar).prayer, .dhuha)

        // Friday 2026-12-04 12:15 -> Shalat Jum'at
        let jumat = calendar.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 12, minute: 15))!
        XCTAssertEqual(PrayerDetector.detectPrayerType(for: jumat, calendar: calendar).prayer, .shalatJumat)
        XCTAssertEqual(PrayerType.shalatJumat.canonicalDocsKey, .dzuhur)

        let ashar = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 15, minute: 30))!
        XCTAssertEqual(PrayerDetector.detectPrayerType(for: ashar, calendar: calendar).prayer, .ashar)

        let maghrib = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 18, minute: 10))!
        XCTAssertEqual(PrayerDetector.detectPrayerType(for: maghrib, calendar: calendar).prayer, .maghrib)

        let isya = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 19, minute: 45))!
        XCTAssertEqual(PrayerDetector.detectPrayerType(for: isya, calendar: calendar).prayer, .isya)
    }

    func testWatermarkTimestampMatchesIndonesianGPSFormat() {
        let tz = TimeZone(secondsFromGMT: 7 * 3600)!
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 12, minute: 40))!
        let formatted = PrayerDetector.formatWatermarkTimestamp(date, calendar: calendar, timeZone: tz)
        XCTAssertEqual(formatted, "Rabu, 02/12/2026 12:40 GMT+07.00")
    }

    func testFridayJumatAndDzuhurHistoryEquivalence() {
        let history: PrayerHistoryMap = [
            "2026-12-04": [
                "DZUHUR": PrayerHistoryEntry(sentAt: "2026-12-04", waktu: "12:15", source: "auto", tabTitle: "DHUHUR&JUMAT")
            ]
        ]
        XCTAssertNotNil(PrayerDetector.recordFor(prayer: .shalatJumat, on: "2026-12-04", in: history))
        XCTAssertNotNil(PrayerDetector.recordFor(prayer: .dzuhur, on: "2026-12-04", in: history))
    }

    func testExtractsDocsIDFromFullURLOrRawID() {
        let url = "https://docs.google.com/document/d/1X7qImiF13UCqWBapT9Hnxn621DkuJGMrRK_9hl1oaJQ/edit?tab=t.0"
        XCTAssertEqual(AppConstants.extractDocsID(from: url), "1X7qImiF13UCqWBapT9Hnxn621DkuJGMrRK_9hl1oaJQ")
        XCTAssertEqual(AppConstants.extractDocsID(from: "1X7qImiF13UCqWBapT9Hnxn621DkuJGMrRK_9hl1oaJQ"), "1X7qImiF13UCqWBapT9Hnxn621DkuJGMrRK_9hl1oaJQ")
    }

    func testAnnotateAndSortBatchOrdersOldestFirstAndFlagsDocsDuplicates() {
        let dummyPhoto = CapturedPhoto(
            id: UUID(),
            jpegData: Data([0xFF, 0xD8]),
            fileName: "test.jpg",
            capturedAt: Date(),
            source: .gallery,
            location: nil,
            hasWatermark: true
        )
        let newer = BatchPhotoItem(
            id: UUID(), photo: dummyPhoto, tanggal: "2026-12-06", waktu: "12:15",
            jenisIbadah: .dzuhur, hasExifDate: true, aiReason: nil, detectionReason: "",
            timeReadFailed: false, isDuplicate: false, alreadySubmitted: false, sent: false
        )
        let older = BatchPhotoItem(
            id: UUID(), photo: dummyPhoto, tanggal: "2026-12-04", waktu: "04:40",
            jenisIbadah: .subuh, hasExifDate: true, aiReason: nil, detectionReason: "",
            timeReadFailed: false, isDuplicate: false, alreadySubmitted: false, sent: false
        )
        let dupOfOlder = BatchPhotoItem(
            id: UUID(), photo: dummyPhoto, tanggal: "2026-12-04", waktu: "04:45",
            jenisIbadah: .subuh, hasExifDate: true, aiReason: nil, detectionReason: "",
            timeReadFailed: false, isDuplicate: false, alreadySubmitted: false, sent: false
        )
        let history: PrayerHistoryMap = [
            "2026-12-06": [
                "DZUHUR": PrayerHistoryEntry(sentAt: "2026-12-06", waktu: "12:10", source: "auto", tabTitle: "DHUHUR&JUMAT")
            ]
        ]

        let sorted = PrayerDetector.annotateAndSortBatch([newer, dupOfOlder, older], against: history)
        XCTAssertEqual(sorted.map(\.tanggal), ["2026-12-04", "2026-12-04", "2026-12-06"])
        XCTAssertFalse(sorted[0].isDuplicate)
        XCTAssertFalse(sorted[0].alreadySubmitted)
        XCTAssertTrue(sorted[1].isDuplicate)
        XCTAssertTrue(sorted[2].alreadySubmitted)
    }
}

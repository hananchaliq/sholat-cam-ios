import XCTest
@testable import SholatCam

final class CatatanDetectionTests: XCTestCase {
    func testCatatanPresetsIncludeTempatKerjaAndKos() {
        XCTAssertEqual(
            AppConstants.catatanPresets,
            [
                "Berjamaah di Masjid",
                "Berjamaah di Mushola",
                "Sholat di Tempat Kerja",
                "Sholat di Kos",
                "Munfarid di Rumah",
                "Tadarus Al-Quran"
            ]
        )
    }

    func testResolveInitialCatatanUsesAISuggestionWhenAvailable() {
        let work = AppConstants.resolveInitialCatatan(suggested: "Sholat di Tempat Kerja", prayer: .dzuhur)
        XCTAssertEqual(work.catatan, "Sholat di Tempat Kerja")
        XCTAssertTrue(work.fromAI)

        let kos = AppConstants.resolveInitialCatatan(suggested: "  Sholat di Kos  ", prayer: .isya)
        XCTAssertEqual(kos.catatan, "Sholat di Kos")
        XCTAssertTrue(kos.fromAI)

        let ngaji = AppConstants.resolveInitialCatatan(suggested: nil, prayer: .ngajiBersama)
        XCTAssertEqual(ngaji.catatan, "Tadarus Al-Quran")
        XCTAssertFalse(ngaji.fromAI)

        let fallback = AppConstants.resolveInitialCatatan(suggested: nil, prayer: .ashar)
        XCTAssertEqual(fallback.catatan, "Berjamaah di Masjid")
        XCTAssertFalse(fallback.fromAI)
    }

    func testAIAnalysisResultDecodesSuggestedCatatan() throws {
        let json = """
        {
          "isPrayerPhoto": true,
          "detectedDate": "2026-12-08",
          "detectedTime": "12:10",
          "jenisIbadah": "DZUHUR",
          "suggestedCatatan": "Sholat di Tempat Kerja",
          "locationText": "Kantor PKL",
          "reason": "Sholat di ruang kerja"
        }
        """
        let decoded = try JSONDecoder().decode(AIAnalysisResult.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.suggestedCatatan, "Sholat di Tempat Kerja")
    }

    @MainActor
    func testBatchAndSubmitCatatanStaySynchronized() {
        let suiteName = "CatatanDetectionTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Failed to create isolated UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(userDefaults: defaults)
        let photo = CapturedPhoto(
            id: UUID(),
            jpegData: Data([0xFF, 0xD8, 0xFF]),
            fileName: "test.jpg",
            capturedAt: Date(),
            source: .gallery,
            location: nil,
            hasWatermark: true
        )
        let batchItem = BatchPhotoItem(
            id: UUID(),
            photo: photo,
            tanggal: "2026-12-08",
            waktu: "12:15",
            jenisIbadah: .dzuhur,
            catatan: "Sholat di Kos",
            aiCatatanDetected: true,
            hasExifDate: true,
            aiReason: "Kamar kos",
            detectionReason: "Rentang waktu Dzuhur",
            timeReadFailed: false,
            isDuplicate: false,
            alreadySubmitted: false,
            sent: false
        )

        state.batchItems = [batchItem]
        state.selectBatchItemForSubmit(batchItem)
        XCTAssertEqual(state.submitCatatan, "Sholat di Kos")
        XCTAssertTrue(state.submitCatatanFromAI)

        // Editing from SubmissionView updates the active batch item & clears AI badge
        state.updateSubmitCatatan("Sholat di Tempat Kerja")
        XCTAssertEqual(state.submitCatatan, "Sholat di Tempat Kerja")
        XCTAssertFalse(state.submitCatatanFromAI)
        XCTAssertEqual(state.batchItems.first?.catatan, "Sholat di Tempat Kerja")
        XCTAssertEqual(state.batchItems.first?.aiCatatanDetected, false)

        // Editing inline from GalleryView updates active SubmissionView state
        state.updateBatchItemCatatan(id: batchItem.id, catatan: "Munfarid di Rumah")
        XCTAssertEqual(state.submitCatatan, "Munfarid di Rumah")
        XCTAssertFalse(state.submitCatatanFromAI)
        XCTAssertEqual(state.batchItems.first?.catatan, "Munfarid di Rumah")
    }

    @MainActor
    func testManualCatatanEditCancelsPendingCameraAnalysis() {
        let suiteName = "CatatanDetectionTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Failed to create isolated UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(userDefaults: defaults)
        let capturedDate = PrayerDetector.parseYMD("2026-11-12")
        let photo = CapturedPhoto(
            id: UUID(),
            jpegData: Data([0xFF, 0xD8, 0xFF]),
            fileName: "cam.jpg",
            capturedAt: capturedDate,
            source: .camera,
            location: nil,
            hasWatermark: true
        )

        state.handleCameraCaptured(photo)
        XCTAssertTrue(state.isAnalyzingSubmitCatatan)
        XCTAssertEqual(state.submitTanggal, "2026-11-12")

        // User chooses shortcut immediately -> cancels pending analysis & keeps date intact
        state.updateSubmitCatatan("Sholat di Kos")
        XCTAssertFalse(state.isAnalyzingSubmitCatatan)
        XCTAssertEqual(state.submitCatatan, "Sholat di Kos")
        XCTAssertEqual(state.submitTanggal, "2026-11-12")
    }
}

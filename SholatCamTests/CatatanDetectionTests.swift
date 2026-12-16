import XCTest
@testable import SholatCam

final class CatatanDetectionTests: XCTestCase {
    func testCatatanPresetsIncludeAll14CuratedOptions() {
        XCTAssertEqual(AppConstants.catatanPresets.count, 14)
        XCTAssertTrue(AppConstants.catatanPresets.contains("Sholat di Tempat Kerja"))
        XCTAssertTrue(AppConstants.catatanPresets.contains("Berjamaah di Tempat Kerja"))
        XCTAssertTrue(AppConstants.catatanPresets.contains("Sholat di Kos"))
        XCTAssertTrue(AppConstants.catatanPresets.contains("Sholat Jumat di Masjid"))
        XCTAssertTrue(AppConstants.catatanPresets.contains("Sholat di Sekolah / Madrasah"))
        XCTAssertTrue(AppConstants.catatanPresets.contains("Sholat di Ruang Praktik / Lab"))
        XCTAssertTrue(AppConstants.catatanPresets.contains("Sholat dalam Perjalanan (Musafir)"))
    }

    func testResolveInitialCatatanUsesAISuggestionWhenAvailable() {
        let work = AppConstants.resolveInitialCatatan(suggested: "Sholat di Tempat Kerja", prayer: .dzuhur)
        XCTAssertEqual(work.catatan, "Sholat di Tempat Kerja")
        XCTAssertTrue(work.fromAI)

        let kos = AppConstants.resolveInitialCatatan(suggested: "  Sholat di Kos  ", prayer: .isya)
        XCTAssertEqual(kos.catatan, "Sholat di Kos")
        XCTAssertTrue(kos.fromAI)

        let jumat = AppConstants.resolveInitialCatatan(suggested: nil, prayer: .shalatJumat)
        XCTAssertEqual(jumat.catatan, "Sholat Jumat di Masjid")
        XCTAssertFalse(jumat.fromAI)

        let ngaji = AppConstants.resolveInitialCatatan(suggested: nil, prayer: .ngajiBersama)
        XCTAssertEqual(ngaji.catatan, "Tadarus Al-Quran")
        XCTAssertFalse(ngaji.fromAI)

        let fallback = AppConstants.resolveInitialCatatan(suggested: nil, prayer: .ashar)
        XCTAssertEqual(fallback.catatan, "Berjamaah di Masjid")
        XCTAssertFalse(fallback.fromAI)
    }

    func testAIAnalysisResultDecodesSuggestedCatatanAndPhotoQuality() throws {
        let json = """
        {
          "isPrayerPhoto": true,
          "detectedDate": "2026-12-08",
          "detectedTime": "12:10",
          "jenisIbadah": "DZUHUR",
          "suggestedCatatan": "Sholat di Tempat Kerja",
          "catatanConfidence": "high",
          "photoQuality": "dark",
          "qualityNote": "Pencahayaan ruangan cukup redup",
          "locationText": "Kantor PKL",
          "reason": "Sholat di ruang kerja"
        }
        """
        let decoded = try JSONDecoder().decode(AIAnalysisResult.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.suggestedCatatan, "Sholat di Tempat Kerja")
        XCTAssertEqual(decoded.catatanConfidence, "high")
        XCTAssertEqual(decoded.photoQuality, "dark")
        XCTAssertEqual(decoded.qualityNote, "Pencahayaan ruangan cukup redup")
    }

    @MainActor
    func testCustomCatatanPresetsPersistInUserDefaults() {
        let suiteName = "CatatanCustomTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Failed to create isolated UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state1 = AppState(userDefaults: defaults)
        state1.addCustomCatatanPreset("Sholat di Bengkel PKL")
        state1.addCustomCatatanPreset("Berjamaah di Masjid") // Built-in ignored
        XCTAssertEqual(state1.customCatatanPresets, ["Sholat di Bengkel PKL"])

        let state2 = AppState(userDefaults: defaults)
        XCTAssertEqual(state2.customCatatanPresets, ["Sholat di Bengkel PKL"])

        state2.removeCustomCatatanPreset("Sholat di Bengkel PKL")
        XCTAssertTrue(state2.customCatatanPresets.isEmpty)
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

        state.updateSubmitCatatan("Sholat di Tempat Kerja")
        XCTAssertEqual(state.submitCatatan, "Sholat di Tempat Kerja")
        XCTAssertFalse(state.submitCatatanFromAI)
        XCTAssertEqual(state.batchItems.first?.catatan, "Sholat di Tempat Kerja")
        XCTAssertEqual(state.batchItems.first?.aiCatatanDetected, false)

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

        state.updateSubmitCatatan("Sholat di Kos")
        XCTAssertFalse(state.isAnalyzingSubmitCatatan)
        XCTAssertEqual(state.submitCatatan, "Sholat di Kos")
        XCTAssertEqual(state.submitTanggal, "2026-11-12")
    }
}

import Foundation
import UIKit

enum AppTab: String, CaseIterable, Identifiable {
    case schedule
    case camera
    case gallery
    case submit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .schedule: return "Jadwal"
        case .camera: return "Kamera"
        case .gallery: return "Galeri"
        case .submit: return "Kirim"
        }
    }

    var systemImage: String {
        switch self {
        case .schedule: return "calendar.badge.clock"
        case .camera: return "camera.fill"
        case .gallery: return "photo.stack.fill"
        case .submit: return "paperplane.fill"
        }
    }
}

/// Canonical 8 Google Docs tabs + Friday Jum'at alias
enum PrayerType: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case subuh = "SUBUH"
    case dzuhur = "DZUHUR"
    case shalatJumat = "SHALAT JUM'AT"
    case ashar = "ASHAR"
    case maghrib = "MAGHRIB"
    case isya = "ISYA"
    case dhuha = "DHUHA"
    case ngajiBersama = "NGAJI BERSAMA"
    case tahajud = "TAHAJUD"

    var id: String { rawValue }

    /// The 8 distinct Google Docs tabs (Friday Jum'at maps to DHUHUR&JUMAT)
    static let docsTabCases: [PrayerType] = [
        .subuh, .dzuhur, .ashar, .maghrib, .isya, .dhuha, .ngajiBersama, .tahajud
    ]

    var canonicalDocsKey: PrayerType {
        self == .shalatJumat ? .dzuhur : self
    }

    var isWajib: Bool {
        switch self {
        case .subuh, .dzuhur, .shalatJumat, .ashar, .maghrib, .isya:
            return true
        case .dhuha, .ngajiBersama, .tahajud:
            return false
        }
    }

    var displayLabel: String {
        switch self {
        case .subuh: return "Subuh"
        case .dzuhur: return "Dzuhur"
        case .shalatJumat: return "Shalat Jum'at"
        case .ashar: return "Ashar"
        case .maghrib: return "Maghrib"
        case .isya: return "Isya"
        case .dhuha: return "Dhuha"
        case .ngajiBersama: return "Mengaji"
        case .tahajud: return "Tahajjud"
        }
    }

    var shortLabel: String {
        switch self {
        case .subuh: return "Subuh"
        case .dzuhur: return "Dhuhur"
        case .shalatJumat: return "Jum'at"
        case .ashar: return "Ashar"
        case .maghrib: return "Magrib"
        case .isya: return "Isya"
        case .dhuha: return "Dhuha"
        case .ngajiBersama: return "Mengaji"
        case .tahajud: return "Tahajjud"
        }
    }

    var docsTabName: String {
        switch self {
        case .subuh: return "SUBUH"
        case .dzuhur, .shalatJumat: return "DHUHUR&JUMAT"
        case .ashar: return "ASHAR"
        case .maghrib: return "MAGRIB"
        case .isya: return "ISYA"
        case .dhuha: return "DHUHA"
        case .ngajiBersama: return "MENGAJI"
        case .tahajud: return "TAHAJJUD"
        }
    }

    static func fromAPIString(_ raw: String?) -> PrayerType? {
        guard let upper = raw?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(), !upper.isEmpty else {
            return nil
        }
        if let exact = PrayerType(rawValue: upper) { return exact }
        if upper.contains("SUBUH") { return .subuh }
        if upper.contains("DHUHUR") || upper.contains("DZUHUR") || upper.contains("JUMAT") || upper.contains("JUM'AT") {
            return .dzuhur
        }
        if upper.contains("ASHAR") || upper.contains("ASAR") { return .ashar }
        if upper.contains("MAGRIB") || upper.contains("MAGHRIB") { return .maghrib }
        if upper.contains("ISYA") || upper.contains("ISHA") { return .isya }
        if upper.contains("DHUHA") || upper.contains("DUHA") { return .dhuha }
        if upper.contains("MENGAJI") || upper.contains("NGAJI") { return .ngajiBersama }
        if upper.contains("TAHAJJUD") || upper.contains("TAHAJUD") { return .tahajud }
        return nil
    }
}

struct PrayerHistoryEntry: Codable, Equatable, Sendable {
    let sentAt: String
    let waktu: String
    let source: String
    let tabTitle: String?
}

/// Date string ("YYYY-MM-DD") -> PrayerType rawValue -> Entry
typealias PrayerHistoryMap = [String: [String: PrayerHistoryEntry]]

struct DailyPrayerTimes: Equatable, Sendable {
    let subuh: String
    let dhuha: String
    let dzuhur: String
    let ashar: String
    let maghrib: String
    let isya: String
    let tahajud: String
    let ngajiBersama: String
    let sourceLabel: String

    static let fallback = DailyPrayerTimes(
        subuh: "04:20",
        dhuha: "06:15",
        dzuhur: "11:45",
        ashar: "15:10",
        maghrib: "17:55",
        isya: "19:08",
        tahajud: "02:30",
        ngajiBersama: "18:30",
        sourceLabel: "Estimasi WIB"
    )

    func time(for prayer: PrayerType) -> String {
        switch prayer {
        case .subuh: return subuh
        case .dhuha: return dhuha
        case .dzuhur, .shalatJumat: return dzuhur
        case .ashar: return ashar
        case .maghrib: return maghrib
        case .isya: return isya
        case .tahajud: return tahajud
        case .ngajiBersama: return ngajiBersama
        }
    }
}

struct ScheduledPrayerItem: Identifiable, Equatable, Sendable {
    let prayer: PrayerType
    let label: String
    let isWajib: Bool

    var id: String { prayer.rawValue }
}

struct LocationInfo: Equatable, Sendable {
    let latitude: Double
    let longitude: Double
    let accuracy: Double?
    let regionTitle: String
    let fullAddress: String
}

struct StudentProfile: Codable, Equatable, Sendable {
    var namaSiswa: String
    var kelas: String
    var jenisKelamin: String
    var customNote: String

    static let `default` = StudentProfile(
        namaSiswa: "Hanan Chaliq",
        kelas: "XII PPLG 1",
        jenisKelamin: "Laki-laki",
        customNote: "Captured by GPS Map Camera"
    )

    static let kelasOptions: [String] = [
        "X PPLG 1", "X PPLG 2", "X DKV 1", "X DKV 2",
        "XI PPLG 1", "XI PPLG 2", "XI DKV 1", "XI DKV 2",
        "XII PPLG 1", "XII PPLG 2", "XII DKV 1", "XII DKV 2"
    ]

    static let jenisKelaminOptions: [String] = ["Laki-laki", "Perempuan"]
}

enum AspectRatioOption: String, CaseIterable, Identifiable, Sendable {
    case square = "1:1"
    case portrait34 = "3:4"
    case tall916 = "9:16"

    var id: String { rawValue }

    var numericRatio: CGFloat {
        switch self {
        case .square: return 1.0
        case .portrait34: return 3.0 / 4.0
        case .tall916: return 9.0 / 16.0
        }
    }
}

struct CapturedPhoto: Identifiable, Sendable {
    let id: UUID
    let jpegData: Data
    let fileName: String
    let capturedAt: Date
    let source: PhotoSource
    let location: LocationInfo?
    let hasWatermark: Bool

    enum PhotoSource: String, Sendable {
        case camera
        case gallery
    }

    var sizeKB: Int {
        max(1, Int(round(Double(jpegData.count) / 1024.0)))
    }
}

struct AIAnalysisResult: Codable, Equatable, Sendable {
    let isPrayerPhoto: Bool?
    let detectedDate: String?
    let detectedTime: String?
    let jenisIbadah: String?
    let suggestedCatatan: String?
    let catatanConfidence: String?
    let photoQuality: String?
    let qualityNote: String?
    let locationText: String?
    let reason: String?
}

struct BatchPhotoItem: Identifiable, Sendable {
    let id: UUID
    let photo: CapturedPhoto
    var tanggal: String
    var waktu: String
    var jenisIbadah: PrayerType
    var catatan: String = "Berjamaah di Masjid"
    var aiCatatanDetected: Bool = false
    var aiCatatanConfidence: String? = nil
    var aiPhotoQuality: String? = nil
    var aiQualityNote: String? = nil
    var hasExifDate: Bool
    var aiReason: String?
    var detectionReason: String
    var timeReadFailed: Bool
    var isDuplicate: Bool
    var alreadySubmitted: Bool
    var sent: Bool
}

enum CatatanCategory: String, CaseIterable, Identifiable, Sendable {
    case all
    case masjid
    case kerja
    case rumah
    case khusus
    case custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "Semua"
        case .masjid: return "Masjid"
        case .kerja: return "Kerja & Sekolah"
        case .rumah: return "Kos & Rumah"
        case .khusus: return "Perjalanan"
        case .custom: return "Custom"
        }
    }

    var builtInItems: [String] {
        switch self {
        case .all:
            return AppConstants.catatanPresets
        case .masjid:
            return [
                "Berjamaah di Masjid",
                "Berjamaah di Mushola",
                "Sholat Jumat di Masjid",
                "Munfarid di Masjid",
                "Munfarid di Mushola"
            ]
        case .kerja:
            return [
                "Sholat di Tempat Kerja",
                "Berjamaah di Tempat Kerja",
                "Sholat di Sekolah / Madrasah",
                "Sholat di Ruang Praktik / Lab"
            ]
        case .rumah:
            return [
                "Sholat di Kos",
                "Munfarid di Rumah",
                "Berjamaah di Rumah"
            ]
        case .khusus:
            return [
                "Sholat dalam Perjalanan (Musafir)",
                "Tadarus Al-Quran"
            ]
        case .custom:
            return []
        }
    }
}

struct ToastBannerItem: Identifiable, Equatable {
    enum Kind {
        case success
        case error
        case info
    }

    let id = UUID()
    let kind: Kind
    let message: String
}

enum AppConstants {
    static let apiBaseURL = "https://sholat.naan.my.id"
    static let defaultDocsID = "1X7qImiF13UCqWBapT9Hnxn621DkuJGMrRK_9hl1oaJQ"
    static let serviceAccountEmail = "sholat-cam-bot@bugscope-web-1162.iam.gserviceaccount.com"
    static let catatanPresets: [String] = [
        "Berjamaah di Masjid",
        "Berjamaah di Mushola",
        "Sholat Jumat di Masjid",
        "Munfarid di Masjid",
        "Munfarid di Mushola",
        "Sholat di Tempat Kerja",
        "Berjamaah di Tempat Kerja",
        "Sholat di Sekolah / Madrasah",
        "Sholat di Ruang Praktik / Lab",
        "Sholat di Kos",
        "Munfarid di Rumah",
        "Berjamaah di Rumah",
        "Sholat dalam Perjalanan (Musafir)",
        "Tadarus Al-Quran"
    ]

    static func resolveInitialCatatan(
        suggested: String?,
        prayer: PrayerType
    ) -> (catatan: String, fromAI: Bool) {
        if let clean = suggested?.trimmingCharacters(in: .whitespacesAndNewlines), !clean.isEmpty {
            return (clean, true)
        }
        if prayer == .ngajiBersama {
            return ("Tadarus Al-Quran", false)
        }
        if prayer == .shalatJumat {
            return ("Sholat Jumat di Masjid", false)
        }
        return ("Berjamaah di Masjid", false)
    }

    static func extractDocsID(from raw: String) -> String {
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let regex = try? NSRegularExpression(pattern: "/document/d/([a-zA-Z0-9_-]+)"),
              let match = regex.firstMatch(in: clean, range: NSRange(clean.startIndex..., in: clean)),
              let range = Range(match.range(at: 1), in: clean) else {
            return clean
        }
        return String(clean[range])
    }
}

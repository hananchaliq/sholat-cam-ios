import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case serverError(String)
    case decodingError

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "URL layanan tidak valid."
        case .serverError(let msg):
            return msg
        case .decodingError:
            return "Respons server tidak dapat dibaca."
        }
    }
}

private struct DocsHistoryResponse: Decodable {
    let ok: Bool?
    let history: PrayerHistoryMap?
    let error: String?
}

private struct DocsSubmitRequest: Encodable {
    let docId: String
    let tanggal: String
    let waktu: String
    let jenisIbadah: String
    let catatan: String
    let photoBase64: String
    let fileName: String
}

private struct DocsSubmitResponse: Decodable {
    let ok: Bool?
    let tab: String?
    let rowNumber: Int?
    let error: String?
}

private struct DocsDeleteRequest: Encodable {
    let docId: String
    let tanggal: String
    let waktu: String?
    let jenisIbadah: String
}

private struct DocsDeleteResponse: Decodable {
    let ok: Bool?
    let tab: String?
    let deletedCount: Int?
    let remainingRows: Int?
    let error: String?
}

private struct AnalyzePhotoRequest: Encodable {
    let imageBase64: String
    let mimeType: String
}

private struct AnalyzePhotoResponse: Decodable {
    let model: String?
    let result: AIAnalysisResult?
    let error: String?
}

private struct AladhanResponse: Decodable {
    struct DataBlock: Decodable {
        struct Timings: Decodable {
            let Fajr: String?
            let Sunrise: String?
            let Dhuhr: String?
            let Asr: String?
            let Maghrib: String?
            let Isha: String?
            let Lastthird: String?
        }
        let timings: Timings?
    }
    let data: DataBlock?
}

actor SholatAPIClient {
    static let shared = SholatAPIClient()

    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.timeoutIntervalForRequest = 45
        config.timeoutIntervalForResource = 60
        config.waitsForConnectivity = true
        self.session = URLSession(configuration: config)
    }

    func fetchDocsHistory(rawDocID: String) async throws -> PrayerHistoryMap {
        let docID = AppConstants.extractDocsID(from: rawDocID)
        guard !docID.isEmpty else {
            throw APIError.serverError("ID Google Docs belum diatur.")
        }

        var components = URLComponents(string: "\(AppConstants.apiBaseURL)/api/docs-history")
        components?.queryItems = [
            URLQueryItem(name: "docId", value: docID),
            URLQueryItem(name: "_t", value: String(Int(Date().timeIntervalSince1970 * 1000)))
        ]
        guard let url = components?.url else { throw APIError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("no-store", forHTTPHeaderField: "Cache-Control")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.decodingError }
        guard let decoded = try? JSONDecoder().decode(DocsHistoryResponse.self, from: data) else {
            throw APIError.decodingError
        }
        if !(200...299).contains(http.statusCode) || decoded.ok == false {
            throw APIError.serverError(decoded.error ?? "Gagal membaca Google Docs (\(http.statusCode))")
        }
        guard let history = decoded.history else {
            throw APIError.decodingError
        }
        return history
    }

    func submitToDocs(
        rawDocID: String,
        tanggal: String,
        waktu: String,
        jenisIbadah: PrayerType,
        catatan: String,
        jpegData: Data,
        fileName: String
    ) async throws -> String {
        let docID = AppConstants.extractDocsID(from: rawDocID)
        guard !docID.isEmpty else {
            throw APIError.serverError("ID Google Docs belum diisi di Pengaturan.")
        }
        guard let url = URL(string: "\(AppConstants.apiBaseURL)/api/docs-submit") else {
            throw APIError.invalidURL
        }

        let base64String = "data:image/jpeg;base64,\(jpegData.base64EncodedString())"
        let payload = DocsSubmitRequest(
            docId: docID,
            tanggal: tanggal,
            waktu: waktu,
            jenisIbadah: jenisIbadah.canonicalDocsKey.rawValue,
            catatan: catatan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Berjamaah di Masjid"
                : catatan.trimmingCharacters(in: .whitespacesAndNewlines),
            photoBase64: base64String,
            fileName: fileName
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 55
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("SholatCam", forHTTPHeaderField: "X-Requested-With")
        request.httpBody = try JSONEncoder().encode(payload)

        var lastError: Error?
        for attempt in 0..<2 {
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else { throw APIError.decodingError }
                guard let decoded = try? JSONDecoder().decode(DocsSubmitResponse.self, from: data) else {
                    throw APIError.decodingError
                }
                if !(200...299).contains(http.statusCode) || decoded.ok != true {
                    throw APIError.serverError(decoded.error ?? "Gagal mengirim ke Google Docs (\(http.statusCode))")
                }
                return decoded.tab ?? jenisIbadah.docsTabName
            } catch let urlErr as URLError where attempt == 0 {
                lastError = urlErr
                try? await Task.sleep(nanoseconds: 700_000_000)
                continue
            }
        }
        throw lastError ?? APIError.decodingError
    }

    func deleteFromDocs(
        rawDocID: String,
        tanggal: String,
        waktu: String?,
        jenisIbadah: PrayerType
    ) async throws -> String {
        let docID = AppConstants.extractDocsID(from: rawDocID)
        guard !docID.isEmpty else {
            throw APIError.serverError("ID Google Docs belum diisi di Pengaturan.")
        }
        guard let url = URL(string: "\(AppConstants.apiBaseURL)/api/docs-delete") else {
            throw APIError.invalidURL
        }

        let payload = DocsDeleteRequest(
            docId: docID,
            tanggal: tanggal,
            waktu: waktu,
            jenisIbadah: jenisIbadah.canonicalDocsKey.rawValue
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("SholatCam", forHTTPHeaderField: "X-Requested-With")
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.decodingError }
        guard let decoded = try? JSONDecoder().decode(DocsDeleteResponse.self, from: data) else {
            throw APIError.decodingError
        }
        if !(200...299).contains(http.statusCode) || decoded.ok != true {
            throw APIError.serverError(decoded.error ?? "Gagal menghapus dari Google Docs (\(http.statusCode))")
        }
        if decoded.deletedCount == 0 {
            throw APIError.serverError("Baris catatan tidak ditemukan di Google Docs untuk dihapus.")
        }
        return decoded.tab ?? jenisIbadah.docsTabName
    }

    func analyzePhoto(jpegData: Data) async -> AIAnalysisResult? {
        guard let url = URL(string: "\(AppConstants.apiBaseURL)/api/analyze-photo") else {
            return nil
        }

        let payload = AnalyzePhotoRequest(
            imageBase64: jpegData.base64EncodedString(),
            mimeType: "image/jpeg"
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode(payload)

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(AnalyzePhotoResponse.self, from: data)
            return decoded.result
        } catch {
            return nil
        }
    }

    func fetchDailyPrayerTimes(
        for ymd: String,
        latitude: Double?,
        longitude: Double?
    ) async -> DailyPrayerTimes {
        let parts = ymd.split(separator: "-")
        let dateParam = parts.count == 3 ? "\(parts[2])-\(parts[1])-\(parts[0])" : ""
        let lat = latitude ?? -7.766445
        let lng = longitude ?? 110.4187

        guard let url = URL(
            string: "https://api.aladhan.com/v1/timings/\(dateParam)?latitude=\(lat)&longitude=\(lng)&method=20"
        ) else {
            return .fallback
        }

        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return .fallback
            }
            let decoded = try JSONDecoder().decode(AladhanResponse.self, from: data)
            guard let t = decoded.data?.timings else { return .fallback }

            let sunrise = cleanHHMM(t.Sunrise) ?? "05:45"
            let dhuha = addMinutes(sunrise, delta: 20)
            let maghrib = cleanHHMM(t.Maghrib) ?? DailyPrayerTimes.fallback.maghrib

            return DailyPrayerTimes(
                subuh: cleanHHMM(t.Fajr) ?? DailyPrayerTimes.fallback.subuh,
                dhuha: dhuha,
                dzuhur: cleanHHMM(t.Dhuhr) ?? DailyPrayerTimes.fallback.dzuhur,
                ashar: cleanHHMM(t.Asr) ?? DailyPrayerTimes.fallback.ashar,
                maghrib: maghrib,
                isya: cleanHHMM(t.Isha) ?? DailyPrayerTimes.fallback.isya,
                tahajud: cleanHHMM(t.Lastthird) ?? DailyPrayerTimes.fallback.tahajud,
                ngajiBersama: addMinutes(maghrib, delta: 20),
                sourceLabel: latitude != nil ? "Kemenag RI · GPS" : "Kemenag RI"
            )
        } catch {
            return .fallback
        }
    }

    private func cleanHHMM(_ raw: String?) -> String? {
        guard let raw else { return nil }
        guard let regex = try? NSRegularExpression(pattern: "\\d{2}:\\d{2}"),
              let match = regex.firstMatch(in: raw, range: NSRange(raw.startIndex..., in: raw)),
              let range = Range(match.range, in: raw) else {
            return nil
        }
        return String(raw[range])
    }

    private func addMinutes(_ hhmm: String, delta: Int) -> String {
        let parts = hhmm.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else {
            return hhmm
        }
        let total = (h * 60 + m + delta + 1440) % 1440
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

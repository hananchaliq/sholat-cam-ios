import Foundation
import Network
import Observation
import SwiftUI
import UIKit

struct PendingUploadJob: Identifiable, Codable, Sendable {
    let id: UUID
    let tanggal: String
    let waktu: String
    let prayerRaw: String
    let catatan: String
    let jpegData: Data
    let fileName: String
    let batchID: UUID?
    var isUploading: Bool
    var lastError: String?
    let createdAt: Date

    var prayer: PrayerType {
        PrayerType(rawValue: prayerRaw) ?? .dzuhur
    }
}

@Observable
@MainActor
final class AppState {
    // Lifecycle & Security
    var showSplash = true
    var isUnlocked = false
    var activeTab: AppTab = .schedule
    var settingsOpen = false

    // Theme 60-30-10
    var themeID: AppThemeID {
        didSet {
            defaults.set(themeID.rawValue, forKey: Self.themeKey)
        }
    }

    // Persisted last-used camera aspect ratio (defaults to 1:1 only on first install)
    var cameraAspectRatio: AspectRatioOption {
        didSet {
            defaults.set(cameraAspectRatio.rawValue, forKey: Self.aspectRatioKey)
        }
    }

    var palette: ThemePalette { themeID.palette }

    // Profile & Docs config
    var profile: StudentProfile {
        didSet { saveProfile() }
    }

    var googleDocsID: String {
        didSet { defaults.set(googleDocsID, forKey: Self.docsKey) }
    }

    // Cloud Docs History & Prayer Schedule
    var history: PrayerHistoryMap = [:]
    var isSyncingDocs = false
    var isDeletingDocs = false
    var dailyTimes: DailyPrayerTimes = .fallback
    var selectedDate: String = PrayerDetector.formatDateInput(Date())
    var adzanStatusMessage: String?

    // Capture / Submit state
    var activePhoto: CapturedPhoto?
    var activeBatchID: UUID?
    var submitHasExifDate: Bool?
    var submitTanggal: String = PrayerDetector.formatDateInput(Date())
    var submitWaktu: String = PrayerDetector.formatTimeInput(Date())
    var submitPrayer: PrayerType = .dzuhur
    var submitReason: String = "Terdeteksi otomatis"
    var submitCatatan: String = "Berjamaah di Masjid"
    var submitCatatanFromAI = false
    var submitCatatanConfidence: String?
    var submitPhotoQuality: String?
    var submitQualityNote: String?
    var isAnalyzingSubmitCatatan = false

    // User-created custom catatan shortcuts (persisted in UserDefaults)
    var customCatatanPresets: [String] = [] {
        didSet { saveCustomCatatanPresets() }
    }

    // Batch Queue & Persistent Progress (survives tab switches)
    var batchItems: [BatchPhotoItem] = []
    var batchImportProgress: (done: Int, total: Int)?
    var batchSendingStatus: (current: Int, total: Int, label: String)?
    var batchErrorMessage: String?

    // Persistent Background Upload Queue (survives app switch / cellular drops)
    var pendingUploads: [PendingUploadJob] = []
    private var activeUploadIDs: Set<UUID> = []
    private var pathMonitor: NWPathMonitor?

    // Shared Location
    let locationService = LocationService()

    // Toast & Sync coordination
    var toast: ToastBannerItem?
    private var toastTask: Task<Void, Never>?
    private var delayedSyncTask: Task<Void, Never>?
    private var cameraCatatanTask: Task<Void, Never>?
    private var submitCatatanEditedManually = false
    private var docsSyncGeneration = 0
    private var manualHistory: PrayerHistoryMap = [:]

    private let defaults: UserDefaults
    private static let themeKey = "sholatcam_ios_theme_v1"
    static let aspectRatioKey = "sholatcam_ios_camera_aspect_ratio_v1"
    static let customCatatanKey = "sholatcam_ios_custom_catatan_v2"
    private static let profileKey = "sholatcam_ios_profile_v1"
    private static let docsKey = "sholatcam_ios_docs_id_v1"
    private static let manualHistoryKey = "sholatcam_ios_manual_history_v1"
    private static let isoFormatter = ISO8601DateFormatter()

    init(userDefaults: UserDefaults = .standard) {
        self.defaults = userDefaults

        if let raw = userDefaults.string(forKey: Self.themeKey),
           let savedTheme = AppThemeID(rawValue: raw) {
            self.themeID = savedTheme
        } else {
            self.themeID = .emeraldSanctuary
        }

        if let rawAspect = userDefaults.string(forKey: Self.aspectRatioKey),
           let savedAspect = AspectRatioOption(rawValue: rawAspect) {
            self.cameraAspectRatio = savedAspect
        } else {
            self.cameraAspectRatio = .square
        }

        if let data = userDefaults.data(forKey: Self.profileKey),
           let savedProfile = try? JSONDecoder().decode(StudentProfile.self, from: data) {
            self.profile = savedProfile
        } else {
            self.profile = .default
        }

        let savedDocs = userDefaults.string(forKey: Self.docsKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.googleDocsID = savedDocs.isEmpty ? AppConstants.defaultDocsID : savedDocs

        if let mData = userDefaults.data(forKey: Self.manualHistoryKey),
           let savedManual = try? JSONDecoder().decode(PrayerHistoryMap.self, from: mData) {
            self.manualHistory = savedManual
            self.history = savedManual
        }

        if let savedCustom = userDefaults.stringArray(forKey: Self.customCatatanKey) {
            self.customCatatanPresets = savedCustom
        }

        let detected = PrayerDetector.detectPrayerType(for: Date())
        self.submitPrayer = detected.prayer.canonicalDocsKey
        self.submitReason = detected.reason

        loadPendingUploads()
        startNetworkMonitor()
    }

    private static var pendingUploadsFileURL: URL? {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("sholatcam_pending_uploads_v1.json")
    }

    private func loadPendingUploads() {
        guard let url = Self.pendingUploadsFileURL,
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([PendingUploadJob].self, from: data) else {
            return
        }
        pendingUploads = decoded.map { job in
            var copy = job
            copy.isUploading = false
            return copy
        }
    }

    private func savePendingUploads() {
        guard let url = Self.pendingUploadsFileURL else { return }
        if pendingUploads.isEmpty {
            try? FileManager.default.removeItem(at: url)
            return
        }
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let encoded = try? JSONEncoder().encode(Array(pendingUploads.suffix(8))) {
            try? encoded.write(to: url, options: .atomic)
        }
    }

    private func startNetworkMonitor() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            guard path.status == .satisfied else { return }
            Task { @MainActor [weak self] in
                self?.flushPendingUploads()
            }
        }
        monitor.start(queue: DispatchQueue(label: "sholatcam.network.monitor"))
        pathMonitor = monitor
    }

    func enqueueBackgroundUpload(
        tanggal: String,
        waktu: String,
        prayer: PrayerType,
        catatan: String,
        jpegData: Data,
        fileName: String,
        batchID: UUID?
    ) {
        let job = PendingUploadJob(
            id: UUID(),
            tanggal: tanggal,
            waktu: waktu,
            prayerRaw: prayer.canonicalDocsKey.rawValue,
            catatan: catatan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Berjamaah di Masjid"
                : catatan.trimmingCharacters(in: .whitespacesAndNewlines),
            jpegData: jpegData,
            fileName: fileName,
            batchID: batchID,
            isUploading: true,
            lastError: nil,
            createdAt: Date()
        )
        pendingUploads.append(job)
        savePendingUploads()
        Task {
            await processPendingUpload(job.id)
        }
    }

    func flushPendingUploads() {
        for job in pendingUploads where !activeUploadIDs.contains(job.id) {
            Task {
                await processPendingUpload(job.id)
            }
        }
    }

    private func processPendingUpload(_ id: UUID) async {
        guard !activeUploadIDs.contains(id),
              let idx = pendingUploads.firstIndex(where: { $0.id == id }) else {
            return
        }
        activeUploadIDs.insert(id)
        pendingUploads[idx].isUploading = true
        pendingUploads[idx].lastError = nil
        let job = pendingUploads[idx]

        let bgTaskID = UIApplication.shared.beginBackgroundTask(withName: "SholatCamDocsUpload") {
            // Expiration handler: UIApplication ends background execution cleanly
        }
        defer {
            activeUploadIDs.remove(id)
            if bgTaskID != .invalid {
                UIApplication.shared.endBackgroundTask(bgTaskID)
            }
        }

        do {
            let tabName = try await SholatAPIClient.shared.submitToDocs(
                rawDocID: googleDocsID,
                tanggal: job.tanggal,
                waktu: job.waktu,
                jenisIbadah: job.prayer,
                catatan: job.catatan,
                jpegData: job.jpegData,
                fileName: job.fileName
            )
            pendingUploads.removeAll { $0.id == id }
            savePendingUploads()
            recordSubmittedPrayer(tanggal: job.tanggal, prayer: job.prayer, waktu: job.waktu)
            if let batchID = job.batchID {
                markBatchItemSent(batchID)
            }
            Haptics.success()
            showToast(.success, "Terkirim ke tab \(tabName) di Google Docs!")
            Task { await refreshDocsHistory(notify: false) }
        } catch {
            if let failIdx = pendingUploads.firstIndex(where: { $0.id == id }) {
                pendingUploads[failIdx].isUploading = false
                pendingUploads[failIdx].lastError = error.localizedDescription
                savePendingUploads()
            }
            Haptics.error()
            showToast(.error, "Upload tertunda (\(job.prayer.docsTabName)): \(error.localizedDescription)")
        }
    }

    var totalDocsRecords: Int {
        history.values.reduce(0) { $0 + $1.count }
    }

    var cleanDocsID: String {
        AppConstants.extractDocsID(from: googleDocsID)
    }

    var googleDocsURL: URL? {
        let id = cleanDocsID
        guard !id.isEmpty else { return nil }
        return URL(string: "https://docs.google.com/document/d/\(id)/edit")
    }

    var isActiveBatchSent: Bool {
        guard let activeBatchID else { return false }
        return batchItems.first(where: { $0.id == activeBatchID })?.sent ?? false
    }

    func showToast(_ kind: ToastBannerItem.Kind, _ message: String) {
        toastTask?.cancel()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            toast = ToastBannerItem(kind: kind, message: message)
        }
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if !Task.isCancelled {
                withAnimation(.easeOut(duration: 0.2)) {
                    toast = nil
                }
            }
        }
    }

    func cycleTheme() {
        let all = AppThemeID.allCases
        guard let idx = all.firstIndex(of: themeID) else { return }
        let next = all[(idx + 1) % all.count]
        withAnimation(.easeInOut(duration: 0.22)) {
            themeID = next
        }
        Haptics.selection()
        showToast(.info, "Tema aktif: \(next.label)")
    }

    func lockNow() {
        Haptics.medium()
        settingsOpen = false
        withAnimation(.spring(response: 0.38, dampingFraction: 0.85)) {
            isUnlocked = false
        }
    }

    func refreshDocsHistory(notify: Bool = false) async {
        guard !isSyncingDocs else { return }
        let startGeneration = docsSyncGeneration
        isSyncingDocs = true
        defer { isSyncingDocs = false }

        do {
            let docsFresh = try await SholatAPIClient.shared.fetchDocsHistory(rawDocID: googleDocsID)
            // Discard stale response if a local mutation happened while this request was in-flight
            guard startGeneration == docsSyncGeneration else { return }
            let merged = mergeDocsAndManual(docs: docsFresh, manual: manualHistory)
            history = merged
            batchItems = PrayerDetector.annotateAndSortBatch(batchItems, against: docsFresh)
            if notify {
                Haptics.success()
                showToast(.success, "Riwayat tersinkronkan dari 8 tab Google Docs")
            }
        } catch {
            if notify {
                Haptics.error()
                showToast(.error, error.localizedDescription)
            }
        }
    }

    func refreshPrayerTimes(for ymd: String? = nil) async {
        let targetDate = ymd ?? selectedDate
        let loc = locationService.locationInfo
        let fetched = await SholatAPIClient.shared.fetchDailyPrayerTimes(
            for: targetDate,
            latitude: loc?.latitude,
            longitude: loc?.longitude
        )
        guard !Task.isCancelled else { return }
        dailyTimes = fetched
    }

    func enableLocalAdzanReminders() async {
        let today = PrayerDetector.formatDateInput(Date())
        let loc = locationService.locationInfo
        let todayTimes = await SholatAPIClient.shared.fetchDailyPrayerTimes(
            for: today,
            latitude: loc?.latitude,
            longitude: loc?.longitude
        )
        let (ok, message) = await NotificationScheduler.scheduleDailyAdzanNotifications(times: todayTimes)
        adzanStatusMessage = message
        if ok {
            Haptics.success()
            showToast(.success, message)
        } else {
            Haptics.warning()
            showToast(.info, message)
        }
    }

    func togglePrayerRecord(tanggal: String, prayer: PrayerType, waktu: String, checked: Bool) {
        docsSyncGeneration += 1
        let canonical = prayer.canonicalDocsKey
        let key = canonical.rawValue
        var nextManual = manualHistory
        var mDay = nextManual[tanggal] ?? [:]

        var nextHistory = history
        var hDay = nextHistory[tanggal] ?? [:]

        if checked {
            let entry = PrayerHistoryEntry(
                sentAt: Self.isoFormatter.string(from: Date()),
                waktu: waktu,
                source: "manual",
                tabTitle: prayer.docsTabName
            )
            mDay[key] = entry
            hDay[key] = entry
            Haptics.success()
        } else {
            removePrayerKeys(prayer: prayer, canonical: canonical, from: &mDay)
            removePrayerKeys(prayer: prayer, canonical: canonical, from: &hDay)
            Haptics.light()
        }

        if mDay.isEmpty { nextManual.removeValue(forKey: tanggal) } else { nextManual[tanggal] = mDay }
        if hDay.isEmpty { nextHistory.removeValue(forKey: tanggal) } else { nextHistory[tanggal] = hDay }

        manualHistory = nextManual
        saveManualHistory()
        history = nextHistory
    }

    func recordSubmittedPrayer(tanggal: String, prayer: PrayerType, waktu: String) {
        docsSyncGeneration += 1
        let key = prayer.canonicalDocsKey.rawValue
        var nextHistory = history
        var day = nextHistory[tanggal] ?? [:]
        day[key] = PrayerHistoryEntry(
            sentAt: Self.isoFormatter.string(from: Date()),
            waktu: waktu,
            source: "auto",
            tabTitle: prayer.docsTabName
        )
        nextHistory[tanggal] = day
        history = nextHistory
    }

    func deletePrayerFromDocs(tanggal: String, prayer: PrayerType, waktu: String?) async throws {
        guard !isDeletingDocs else {
            throw APIError.serverError("Sedang memproses penghapusan sebelumnya.")
        }
        isDeletingDocs = true
        defer { isDeletingDocs = false }

        let canonical = prayer.canonicalDocsKey
        let cleanTime = (waktu?.isEmpty == true || waktu == "--:--") ? nil : waktu
        let tabTitle = try await SholatAPIClient.shared.deleteFromDocs(
            rawDocID: googleDocsID,
            tanggal: tanggal,
            waktu: cleanTime,
            jenisIbadah: canonical
        )

        applyLocalDeletion(tanggal: tanggal, prayer: prayer)

        Haptics.success()
        showToast(.success, "Baris \(tanggal) dihapus dari tab \(tabTitle) & tabel dirapikan")

        delayedSyncTask?.cancel()
        delayedSyncTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled, let self else { return }
            if self.isSyncingDocs {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            guard !Task.isCancelled else { return }
            await self.refreshDocsHistory(notify: false)
        }
    }

    /// Removes a prayer entry symmetrically from local history, manual cache, and batch queue.
    func applyLocalDeletion(tanggal: String, prayer: PrayerType) {
        docsSyncGeneration += 1
        let canonical = prayer.canonicalDocsKey

        var nextHistory = history
        var hDay = nextHistory[tanggal] ?? [:]
        removePrayerKeys(prayer: prayer, canonical: canonical, from: &hDay)
        if hDay.isEmpty { nextHistory.removeValue(forKey: tanggal) } else { nextHistory[tanggal] = hDay }
        history = nextHistory

        var nextManual = manualHistory
        var mDay = nextManual[tanggal] ?? [:]
        removePrayerKeys(prayer: prayer, canonical: canonical, from: &mDay)
        if mDay.isEmpty { nextManual.removeValue(forKey: tanggal) } else { nextManual[tanggal] = mDay }
        manualHistory = nextManual
        saveManualHistory()

        batchItems = batchItems.map { item in
            guard item.tanggal == tanggal && item.jenisIbadah.canonicalDocsKey == canonical else {
                return item
            }
            var copy = item
            copy.sent = false
            copy.alreadySubmitted = false
            return copy
        }
    }

    private func removePrayerKeys(
        prayer: PrayerType,
        canonical: PrayerType,
        from day: inout [String: PrayerHistoryEntry]
    ) {
        day.removeValue(forKey: canonical.rawValue)
        day.removeValue(forKey: prayer.rawValue)
        if canonical == .dzuhur {
            day.removeValue(forKey: PrayerType.dzuhur.rawValue)
            day.removeValue(forKey: PrayerType.shalatJumat.rawValue)
        }
    }

    func handleCameraCaptured(_ photo: CapturedPhoto) {
        cameraCatatanTask?.cancel()
        let detected = PrayerDetector.detectPrayerType(for: photo.capturedAt)
        let canonical = detected.prayer.canonicalDocsKey
        let initial = AppConstants.resolveInitialCatatan(suggested: nil, prayer: canonical)

        activeBatchID = nil
        activePhoto = photo
        submitHasExifDate = nil
        submitTanggal = PrayerDetector.formatDateInput(photo.capturedAt)
        submitWaktu = PrayerDetector.formatTimeInput(photo.capturedAt)
        submitPrayer = canonical
        submitReason = detected.reason
        submitCatatan = initial.catatan
        submitCatatanFromAI = false
        submitCatatanConfidence = nil
        submitPhotoQuality = nil
        submitQualityNote = nil
        submitCatatanEditedManually = false
        isAnalyzingSubmitCatatan = true
        Haptics.success()
        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
            activeTab = .submit
        }

        let photoID = photo.id
        let jpegData = photo.jpegData
        cameraCatatanTask = Task { [weak self] in
            let ai = await SholatAPIClient.shared.analyzePhoto(jpegData: jpegData)
            guard !Task.isCancelled, let self, self.activePhoto?.id == photoID else { return }
            self.isAnalyzingSubmitCatatan = false
            if let quality = ai?.photoQuality {
                self.submitPhotoQuality = quality
                self.submitQualityNote = ai?.qualityNote
            }
            if let suggested = ai?.suggestedCatatan?.trimmingCharacters(in: .whitespacesAndNewlines),
               !suggested.isEmpty,
               !self.submitCatatanEditedManually {
                self.submitCatatan = suggested
                self.submitCatatanFromAI = true
                self.submitCatatanConfidence = ai?.catatanConfidence
            }
        }
    }

    func selectBatchItemForSubmit(_ item: BatchPhotoItem) {
        cameraCatatanTask?.cancel()
        isAnalyzingSubmitCatatan = false
        submitCatatanEditedManually = false
        activeBatchID = item.id
        activePhoto = item.photo
        submitHasExifDate = item.hasExifDate
        submitTanggal = item.tanggal
        submitWaktu = item.waktu
        submitPrayer = item.jenisIbadah.canonicalDocsKey
        submitCatatan = item.catatan
        submitCatatanFromAI = item.aiCatatanDetected
        submitCatatanConfidence = item.aiCatatanConfidence
        submitPhotoQuality = item.aiPhotoQuality
        submitQualityNote = item.aiQualityNote
        submitReason = item.aiReason ?? item.detectionReason
        Haptics.light()
        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
            activeTab = .submit
        }
    }

    func cancelPendingCameraCatatanAnalysis() {
        cameraCatatanTask?.cancel()
        cameraCatatanTask = nil
        isAnalyzingSubmitCatatan = false
        submitCatatanEditedManually = true
    }

    func updateSubmitCatatan(_ nextCatatan: String) {
        cameraCatatanTask?.cancel()
        cameraCatatanTask = nil
        isAnalyzingSubmitCatatan = false
        submitCatatanEditedManually = true
        submitCatatanFromAI = false
        submitCatatan = nextCatatan
        if let activeBatchID {
            batchItems = batchItems.map { item in
                guard item.id == activeBatchID else { return item }
                var copy = item
                copy.catatan = nextCatatan
                copy.aiCatatanDetected = false
                return copy
            }
        }
    }

    func updateBatchItemCatatan(id: UUID, catatan nextCatatan: String) {
        batchItems = batchItems.map { item in
            guard item.id == id else { return item }
            var copy = item
            copy.catatan = nextCatatan
            copy.aiCatatanDetected = false
            return copy
        }
        if activeBatchID == id {
            submitCatatanEditedManually = true
            submitCatatanFromAI = false
            submitCatatan = nextCatatan
        }
    }

    func markBatchItemSent(_ id: UUID) {
        batchItems = batchItems.map { item in
            guard item.id == id else { return item }
            var copy = item
            copy.sent = true
            copy.alreadySubmitted = true
            return copy
        }
    }

    func updateSubmitTime(_ timeStr: String) {
        submitWaktu = timeStr
        let parts = timeStr.split(separator: ":")
        guard parts.count == 2, let hh = Int(parts[0]), let mm = Int(parts[1]) else { return }
        let baseDate = PrayerDetector.parseYMD(submitTanggal)
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: baseDate)
        comps.hour = hh
        comps.minute = mm
        if let parsed = Calendar.current.date(from: comps) {
            let detected = PrayerDetector.detectPrayerType(for: parsed)
            submitPrayer = detected.prayer.canonicalDocsKey
            submitReason = detected.reason
        }
    }

    private func mergeDocsAndManual(docs: PrayerHistoryMap, manual: PrayerHistoryMap) -> PrayerHistoryMap {
        var combined = manual
        for (dateKey, prayers) in docs {
            var day = combined[dateKey] ?? [:]
            for (prayerKey, entry) in prayers {
                day[prayerKey] = entry // Google Docs auto entries always take priority
            }
            combined[dateKey] = day
        }
        return combined
    }

    private func saveProfile() {
        if let encoded = try? JSONEncoder().encode(profile) {
            defaults.set(encoded, forKey: Self.profileKey)
        }
    }

    func addCustomCatatanPreset(_ raw: String) {
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 2 && clean.count <= 64 else { return }
        let builtInLower = Set(AppConstants.catatanPresets.map { $0.lowercased() })
        guard !builtInLower.contains(clean.lowercased()) else { return }
        var filtered = customCatatanPresets.filter { $0.lowercased() != clean.lowercased() }
        filtered.insert(clean, at: 0)
        customCatatanPresets = Array(filtered.prefix(12))
    }

    func removeCustomCatatanPreset(_ target: String) {
        customCatatanPresets = customCatatanPresets.filter { $0.lowercased() != target.lowercased() }
    }

    private func saveCustomCatatanPresets() {
        defaults.set(customCatatanPresets, forKey: Self.customCatatanKey)
    }

    private func saveManualHistory() {
        if let encoded = try? JSONEncoder().encode(manualHistory) {
            defaults.set(encoded, forKey: Self.manualHistoryKey)
        }
    }
}

import Photos
import SwiftUI
import UIKit

struct SubmissionView: View {
    @Environment(AppState.self) private var appState

    @State private var isSubmitting = false
    @State private var statusBanner: (isError: Bool, text: String)?
    @State private var showLightbox = false
    @State private var photoSavedToLibrary = false
    @State private var selectedCatatanCategory: CatatanCategory = .all
    @State private var showCustomShortcutInput = false
    @State private var customShortcutDraft = ""
    @Namespace private var prayerPillNS
    @Namespace private var catatanTabNS

    private var visibleCatatanPresets: [String] {
        switch selectedCatatanCategory {
        case .all:
            return appState.customCatatanPresets + AppConstants.catatanPresets
        case .custom:
            return appState.customCatatanPresets
        default:
            return selectedCatatanCategory.builtInItems
        }
    }

    private var availableCatatanCategories: [CatatanCategory] {
        var list: [CatatanCategory] = [.all, .masjid, .kerja, .rumah, .khusus]
        if !appState.customCatatanPresets.isEmpty {
            list.append(.custom)
        }
        return list
    }

    private var palette: ThemePalette { appState.palette }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerRow

                if let photo = appState.activePhoto {
                    photoPreviewCard(photo)
                    editorCard(photo)
                } else {
                    emptyStateCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 108)
        }
        .fullScreenCover(isPresented: $showLightbox) {
            if let photo = appState.activePhoto {
                PhotoLightboxView(
                    imageData: photo.jpegData,
                    caption: "\(appState.submitPrayer.docsTabName) · \(appState.submitTanggal) \(appState.submitWaktu)"
                )
            }
        }
        .onChange(of: appState.activePhoto?.id) { _, _ in
            photoSavedToLibrary = false
            statusBanner = nil
        }
    }

    private var headerRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Kirim ke Docs")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            Text("Verifikasi tab tujuan, jam 24 jam, dan catatan sebelum masuk tabel.")
                .font(.system(size: 12.5))
                .foregroundStyle(palette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 2)
    }

    private var emptyStateCard: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .frame(width: 60, height: 60)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(palette.fill))

            VStack(spacing: 6) {
                Text("Belum ada foto untuk dikirim")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text("Ambil foto sholat langsung dengan watermark GPS atau pilih foto dari Galeri iPhone terlebih dahulu.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.textMuted)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 10) {
                Button {
                    Haptics.light()
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        appState.activeTab = .camera
                    }
                } label: {
                    Label("Buka Kamera", systemImage: "camera.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(palette.accentForeground)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 46)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.accent10))
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.light()
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        appState.activeTab = .gallery
                    }
                } label: {
                    Label("Import Galeri", systemImage: "photo.stack.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 46)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(palette.base60)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

    private func photoPreviewCard(_ photo: CapturedPhoto) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                showLightbox = true
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    if let uiImage = UIImage(data: photo.jpegData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 280)
                            .clipped()
                    }
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 10, weight: .bold))
                        Text("Perbesar")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.black.opacity(0.65)))
                    .padding(10)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)

            HStack {
                HStack(spacing: 6) {
                    Text("\(photo.sizeKB) KB / 1024 KB")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.fill))

                    Text(photo.source == .camera ? "Kamera GPS" : "Galeri")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.textMuted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.elevated))
                }

                Spacer()

                Button {
                    savePhotoToGallery(photo)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: photoSavedToLibrary ? "checkmark" : "square.and.arrow.down")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(photoSavedToLibrary ? palette.success : palette.textSecondary)
                        Text(photoSavedToLibrary ? "Tersimpan" : "Simpan")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(palette.base60)
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

    private func editorCard(_ photo: CapturedPhoto) -> some View {
        let alreadyRecorded = PrayerDetector.recordFor(
            prayer: appState.submitPrayer,
            on: appState.submitTanggal,
            in: appState.history
        ) != nil

        return VStack(spacing: 0) {
            // Section 1: 8 Docs Tabs Grid
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Tab Tujuan Google Docs")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    HStack(spacing: 4) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 10))
                            .foregroundStyle(palette.accent10)
                        Text(appState.submitReason)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                    ForEach(PrayerType.docsTabCases) { tab in
                        let selected = appState.submitPrayer.canonicalDocsKey == tab
                        Button {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                appState.submitPrayer = tab
                            }
                        } label: {
                            Text(tab.shortLabel)
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(selected ? palette.accentForeground : palette.textMuted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background {
                                    if selected {
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(palette.accent10)
                                            .matchedGeometryEffect(id: "submit-tab-pill", in: prayerPillNS)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(5)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.base60))
            }
            .padding(16)

            Rectangle().fill(palette.separator).frame(height: 1)

            // Section 2: Date, Time & Catatan
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Tanggal")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                        DatePicker(
                            "",
                            selection: Binding(
                                get: { PrayerDetector.parseYMD(appState.submitTanggal) },
                                set: { appState.submitTanggal = PrayerDetector.formatDateInput($0) }
                            ),
                            displayedComponents: .date
                        )
                        .labelsHidden()
                        .tint(palette.accent10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 12).fill(palette.base60))
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Waktu (24 Jam)")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                        DatePicker(
                            "",
                            selection: Binding(
                                get: { submitTimeDate() },
                                set: { appState.updateSubmitTime(PrayerDetector.formatTimeInput($0)) }
                            ),
                            displayedComponents: .hourAndMinute
                        )
                        .labelsHidden()
                        .tint(palette.accent10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 12).fill(palette.base60))
                    }
                }

                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 6) {
                        Text("Keterangan / Catatan (\(AppConstants.catatanPresets.count + appState.customCatatanPresets.count))")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.textMuted)

                        Spacer()

                        if appState.isAnalyzingSubmitCatatan {
                            HStack(spacing: 4) {
                                ProgressView()
                                    .scaleEffect(0.65)
                                    .tint(palette.accent10)
                                Text("AI membaca...")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(palette.textMuted)
                            }
                        } else if appState.submitCatatanFromAI {
                            HStack(spacing: 4) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text(appState.submitCatatanConfidence == "high" ? "AI · Akurat" : "Terdeteksi AI")
                                    .font(.system(size: 10.5, weight: .bold))
                            }
                            .foregroundStyle(palette.accent10)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.accentSoft))
                        }

                        Button {
                            Haptics.light()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                showCustomShortcutInput.toggle()
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "plus")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text("Shortcut")
                                    .font(.system(size: 10.5, weight: .bold))
                            }
                            .foregroundStyle(palette.textSecondary)
                            .padding(.horizontal, 8)
                            .frame(height: 26)
                            .background(
                                Capsule()
                                    .fill(palette.base60)
                                    .overlay(Capsule().strokeBorder(palette.borderSubtle, lineWidth: 1))
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // Category Filter Tabs
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 4) {
                            ForEach(availableCatatanCategories) { cat in
                                let active = selectedCatatanCategory == cat
                                Button {
                                    Haptics.selection()
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                        selectedCatatanCategory = cat
                                    }
                                } label: {
                                    Text(cat == .custom ? "Custom (\(appState.customCatatanPresets.count))" : cat.label)
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(active ? palette.accentForeground : palette.textMuted)
                                        .padding(.horizontal, 10)
                                        .frame(height: 28)
                                        .background {
                                            if active {
                                                Capsule()
                                                    .fill(palette.accent10)
                                                    .matchedGeometryEffect(id: "catatan-cat-pill", in: catatanTabNS)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Inline Custom Shortcut Creator
                    if showCustomShortcutInput {
                        HStack(spacing: 8) {
                            TextField("Misal: Sholat di Bengkel PKL...", text: $customShortcutDraft)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                                .padding(.horizontal, 10)
                                .frame(height: 36)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(palette.base60)
                                )
                            Button("Simpan") {
                                let clean = customShortcutDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard clean.count >= 2 else { return }
                                Haptics.success()
                                appState.addCustomCatatanPreset(clean)
                                appState.updateSubmitCatatan(clean)
                                customShortcutDraft = ""
                                showCustomShortcutInput = false
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(palette.accentForeground)
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.accent10))
                            .buttonStyle(.plain)
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(palette.accentSoft)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(palette.accent10.opacity(0.4), lineWidth: 1)
                                )
                        )
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(visibleCatatanPresets, id: \.self) { preset in
                                let active = appState.submitCatatan == preset
                                let isCustom = appState.customCatatanPresets.contains(preset)
                                HStack(spacing: 4) {
                                    Button {
                                        Haptics.selection()
                                        appState.updateSubmitCatatan(preset)
                                    } label: {
                                        Text(preset)
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(active ? palette.accent10 : palette.textMuted)
                                            .padding(.leading, 10)
                                            .padding(.trailing, isCustom ? 4 : 10)
                                            .frame(minHeight: 34)
                                    }
                                    .buttonStyle(.plain)

                                    if isCustom {
                                        Button {
                                            Haptics.light()
                                            appState.removeCustomCatatanPreset(preset)
                                            if appState.customCatatanPresets.isEmpty && selectedCatatanCategory == .custom {
                                                selectedCatatanCategory = .all
                                            }
                                        } label: {
                                            Image(systemName: "xmark")
                                                .font(.system(size: 9, weight: .bold))
                                                .foregroundStyle(palette.textMuted)
                                                .frame(width: 22, height: 22)
                                        }
                                        .buttonStyle(.plain)
                                        .padding(.trailing, 4)
                                    }
                                }
                                .background {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(active ? palette.accentSoft : palette.base60)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(
                                                    active ? palette.accent10.opacity(0.45) : palette.borderSubtle,
                                                    lineWidth: 1
                                                )
                                        )
                                }
                            }
                        }
                    }

                    TextField(
                        "Contoh: Sholat di Tempat Kerja / Sholat di Kos / Musafir",
                        text: Binding(
                            get: { appState.submitCatatan },
                            set: { appState.updateSubmitCatatan($0) }
                        )
                    )
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(palette.base60)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                )
                        )
                }
            }
            .padding(16)

            Rectangle().fill(palette.separator).frame(height: 1)

            // Section 3: Primary Submit Action
            VStack(spacing: 12) {
                if let quality = appState.submitPhotoQuality, quality != "good" {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(palette.warning)
                        Text(
                            appState.submitQualityNote ?? (
                                quality == "dark"
                                    ? "AI: Foto tampak cukup gelap. Pastikan bukti ibadah jelas."
                                    : quality == "blurry"
                                        ? "AI: Foto tampak agak buram. Tetap bisa dikirim atau foto ulang."
                                        : "AI: Foto kurang menyerupai dokumentasi ibadah — cek kembali sebelum kirim."
                            )
                        )
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(palette.warning)
                        Spacer()
                    }
                    .padding(11)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(palette.warning.opacity(0.14))
                    )
                }

                if alreadyRecorded {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(palette.success)
                        Text("\(appState.submitPrayer.docsTabName) pada \(appState.submitTanggal) sudah tercatat di Google Docs.")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.success)
                        Spacer()
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(palette.successSoft))
                }

                Button {
                    guard !isSubmitting else { return }
                    Task { await submitNow(photo) }
                } label: {
                    HStack(spacing: 8) {
                        if isSubmitting {
                            ProgressView()
                                .tint(palette.accentForeground)
                        } else {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 14, weight: .bold))
                        }
                        Text(
                            isSubmitting
                                ? "Mengirim ke tab \(appState.submitPrayer.docsTabName)..."
                                : "Kirim ke Google Docs (\(appState.submitPrayer.docsTabName))"
                        )
                        .font(.system(size: 14.5, weight: .bold))
                    }
                    .foregroundStyle(palette.accentForeground)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(palette.accent10)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isSubmitting)

                if let status = statusBanner {
                    if status.isError {
                        Text(status.text)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(palette.dangerSoft)
                            )
                    } else {
                        CelebrationBurstView(palette: palette, title: status.text)
                    }
                }

                Text("Foto langsung masuk ke tab \(appState.submitPrayer.docsTabName) (urut tanggal lama → baru), lalu file sementara cloud otomatis dihapus.")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textMuted)
                    .multilineTextAlignment(.center)
            }
            .padding(16)
        }
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

    private func submitTimeDate() -> Date {
        let base = PrayerDetector.parseYMD(appState.submitTanggal)
        let parts = appState.submitWaktu.split(separator: ":")
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: base)
        comps.hour = parts.count == 2 ? Int(parts[0]) : 12
        comps.minute = parts.count == 2 ? Int(parts[1]) : 0
        return Calendar.current.date(from: comps) ?? base
    }

    private func savePhotoToGallery(_ photo: CapturedPhoto) {
        let jpegData = photo.jpegData
        Task {
            let auth = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard auth == .authorized || auth == .limited else {
                Haptics.error()
                appState.showToast(.error, "Izin simpan foto ke Galeri ditolak di Pengaturan iPhone.")
                return
            }
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    let req = PHAssetCreationRequest.forAsset()
                    req.addResource(with: .photo, data: jpegData, options: nil)
                }
                photoSavedToLibrary = true
                Haptics.success()
                appState.showToast(.info, "Foto berhasil disimpan ke Galeri iPhone")
            } catch {
                Haptics.error()
                appState.showToast(.error, "Gagal menyimpan foto ke Galeri iPhone.")
            }
        }
    }

    private func submitNow(_ photo: CapturedPhoto) async {
        appState.cancelPendingCameraCatatanAnalysis()
        isSubmitting = true
        statusBanner = nil
        defer { isSubmitting = false }

        do {
            let cleanCatatan = appState.submitCatatan.trimmingCharacters(in: .whitespacesAndNewlines)
            let tabName = try await SholatAPIClient.shared.submitToDocs(
                rawDocID: appState.googleDocsID,
                tanggal: appState.submitTanggal,
                waktu: appState.submitWaktu,
                jenisIbadah: appState.submitPrayer,
                catatan: cleanCatatan.isEmpty ? "Berjamaah di Masjid" : cleanCatatan,
                jpegData: photo.jpegData,
                fileName: photo.fileName
            )
            appState.recordSubmittedPrayer(
                tanggal: appState.submitTanggal,
                prayer: appState.submitPrayer,
                waktu: appState.submitWaktu
            )
            if let batchID = appState.activeBatchID {
                appState.markBatchItemSent(batchID)
            }
            let msg = "Berhasil dikirim ke tab \(tabName) di Google Docs!"
            statusBanner = (false, msg)
            Haptics.success()
            appState.showToast(.success, msg)
            Task { await appState.refreshDocsHistory(notify: false) }
        } catch {
            let msg = error.localizedDescription
            statusBanner = (true, msg)
            Haptics.error()
            appState.showToast(.error, msg)
        }
    }
}

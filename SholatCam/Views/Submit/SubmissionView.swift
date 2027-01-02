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

    private var palette: ThemePalette { appState.palette }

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

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                if let photo = appState.activePhoto {
                    photoStageCard(photo)
                        .staggeredEntrance(index: 0)
                    editorDockCard(photo)
                        .staggeredEntrance(index: 1)
                } else {
                    emptyStudioCard
                        .staggeredEntrance(index: 0)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 114)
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

    // MARK: - Empty State Studio

    private var emptyStudioCard: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(palette.accentSoft)
                    .frame(width: 84, height: 84)
                    .overlay(Circle().strokeBorder(palette.accent10.opacity(0.42), lineWidth: 1.1))
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(palette.accent10)
            }

            VStack(spacing: 6) {
                Text("Siap Kirim ke Google Docs")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)

                Text("Ambil foto dari Kamera atau pilih dari Galeri untuk verifikasi tab, jam 24 jam, dan catatan otomatis.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(palette.textMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            HStack(spacing: 10) {
                Button {
                    Haptics.medium()
                    withAnimation(LivingMotion.liquid) {
                        appState.activeTab = .camera
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 13.5, weight: .bold))
                        Text("Buka Kamera")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(palette.accentForeground)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Capsule().fill(palette.accent10))
                    .shadow(color: palette.accent10.opacity(0.30), radius: 10, y: 4)
                }
                .buttonStyle(TactileSpringButtonStyle())

                Button {
                    Haptics.light()
                    withAnimation(LivingMotion.liquid) {
                        appState.activeTab = .gallery
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "photo.stack.fill")
                            .font(.system(size: 13.5, weight: .bold))
                        Text("Galeri")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(palette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .noirGlassPill(palette: palette)
                }
                .buttonStyle(TactileSpringButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 34)
        .frame(maxWidth: .infinity)
        .noirGlassCard(palette: palette, cornerRadius: 28, tintAccent: true)
    }

    // MARK: - 1. Photo Stage Preview Card

    private func photoStageCard(_ photo: CapturedPhoto) -> some View {
        VStack(spacing: 12) {
            Button {
                Haptics.light()
                showLightbox = true
            } label: {
                ZStack(alignment: .topLeading) {
                    if let uiImage = ImageDecodeCache.image(for: photo.id, data: photo.jpegData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 250)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(palette.borderStrong, lineWidth: 0.9)
                            )
                    } else {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(palette.elevated)
                            .frame(height: 250)
                    }

                    // Floating top-left target badge
                    HStack(spacing: 6) {
                        Circle()
                            .fill(palette.accent10)
                            .frame(width: 6.5, height: 6.5)
                        Text(appState.submitPrayer.docsTabName)
                            .font(.system(size: 10.5, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.68))
                            .overlay(Capsule().strokeBorder(palette.accent10.opacity(0.5), lineWidth: 0.85))
                    )
                    .padding(12)
                }
                .overlay(alignment: .bottomTrailing) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 10, weight: .bold))
                        Text("Perbesar")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.black.opacity(0.65)))
                    .padding(12)
                }
            }
            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.98))

            // Telemetry + Save to iPhone Library Row
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: photo.source == .camera ? "camera.fill" : "photo.fill")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(palette.accent10)
                    Text(photo.source == .camera ? "Kamera" : "Galeri")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(Capsule().fill(palette.elevated))

                if let hasExif = appState.submitHasExifDate {
                    Text(hasExif ? "EXIF OK" : "Jam Lokal")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(hasExif ? palette.success : palette.textMuted)
                        .padding(.horizontal, 9)
                        .frame(height: 32)
                        .background(Capsule().fill(hasExif ? palette.successSoft : palette.elevated))
                }

                Spacer(minLength: 4)

                Button {
                    savePhotoToGallery(photo)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: photoSavedToLibrary ? "checkmark.circle.fill" : "square.and.arrow.down")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(photoSavedToLibrary ? palette.success : palette.accent10)
                        Text(photoSavedToLibrary ? "Tersimpan" : "Simpan")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .noirGlassPill(palette: palette)
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.92))
            }
        }
        .padding(14)
        .noirGlassCard(palette: palette, cornerRadius: 26)
    }

    // MARK: - 2. Verification & Submit Dock

    private func editorDockCard(_ photo: CapturedPhoto) -> some View {
        let alreadyRecorded = PrayerDetector.recordFor(
            prayer: appState.submitPrayer,
            on: appState.submitTanggal,
            in: appState.history
        ) != nil

        return VStack(alignment: .leading, spacing: 18) {
            // Section 1: 8 Docs Tabs Sliding Rail
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Tab Tujuan Docs")
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    HStack(spacing: 4) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.accent10)
                        Text(appState.submitReason)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(PrayerType.docsTabCases) { tab in
                            let selected = appState.submitPrayer.canonicalDocsKey == tab
                            Button {
                                Haptics.selection()
                                withAnimation(LivingMotion.liquid) {
                                    appState.submitPrayer = tab
                                }
                            } label: {
                                Text(tab.shortLabel)
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(selected ? palette.accentForeground : palette.textSecondary)
                                    .padding(.horizontal, 14)
                                    .frame(height: 38)
                                    .background {
                                        if selected {
                                            Capsule()
                                                .fill(palette.accent10)
                                                .shadow(color: palette.accent10.opacity(0.32), radius: 8, y: 2)
                                                .matchedGeometryEffect(id: "submit-prayer-pill", in: prayerPillNS)
                                        } else {
                                            Capsule()
                                                .fill(palette.elevated)
                                                .overlay(Capsule().strokeBorder(palette.borderSubtle, lineWidth: 0.85))
                                        }
                                    }
                            }
                            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.93))
                        }
                    }
                    .padding(.vertical, 2)
                }

                if alreadyRecorded {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.warning)
                        Text("Tab \(appState.submitPrayer.docsTabName) pada \(appState.submitTanggal) sudah tercatat di Docs.")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.warning)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(palette.warning.opacity(0.14))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(palette.warning.opacity(0.32), lineWidth: 0.85))
                    )
                }
            }

            Rectangle().fill(palette.separator).frame(height: 0.8)

            // Section 2: Date & 24h Time Bento
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("TANGGAL")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .tracking(0.8)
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
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(palette.base60.opacity(0.75))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(palette.borderSubtle, lineWidth: 0.85))
                )

                VStack(alignment: .leading, spacing: 5) {
                    Text("JAM (24H)")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(palette.textMuted)
                    DatePicker(
                        "",
                        selection: Binding(
                            get: { submitTimeDate() },
                            set: { appState.submitWaktu = PrayerDetector.formatTimeInput($0) }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    .tint(palette.accent10)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(palette.base60.opacity(0.75))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(palette.borderSubtle, lineWidth: 0.85))
                )
            }

            Rectangle().fill(palette.separator).frame(height: 0.8)

            // Section 3: Catatan + AI Badge + Custom Shortcuts
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text("Catatan Ibadah")
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)

                    Spacer()

                    if appState.isAnalyzingSubmitCatatan {
                        HStack(spacing: 5) {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(palette.accent10)
                            Text("AI...")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(palette.accent10)
                        }
                    } else if appState.submitCatatanFromAI {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 9.5, weight: .bold))
                            Text(appState.submitCatatanConfidence == "high" ? "AI · Akurat" : "AI")
                                .font(.system(size: 10.5, weight: .bold))
                        }
                        .foregroundStyle(palette.accent10)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(palette.accentSoft))
                    }

                    Button {
                        Haptics.light()
                        withAnimation(LivingMotion.liquid) {
                            showCustomShortcutInput.toggle()
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: showCustomShortcutInput ? "xmark" : "plus")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("Shortcut")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 9)
                        .frame(height: 28)
                        .noirGlassPill(palette: palette)
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.92))
                }

                TextField("Berjamaah di Masjid...", text: Binding(
                    get: { appState.submitCatatan },
                    set: { appState.updateSubmitCatatan($0) }
                ))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.base60.opacity(0.78))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.borderStrong, lineWidth: 0.9))
                )

                if showCustomShortcutInput {
                    HStack(spacing: 8) {
                        TextField("Misal: Sholat di Bengkel PKL...", text: $customShortcutDraft)
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                            .padding(.horizontal, 11)
                            .frame(height: 38)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(palette.base60))

                        Button {
                            let trimmed = customShortcutDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            Haptics.success()
                            appState.addCustomCatatanPreset(trimmed)
                            appState.updateSubmitCatatan(trimmed)
                            customShortcutDraft = ""
                            withAnimation(LivingMotion.liquid) {
                                showCustomShortcutInput = false
                            }
                        } label: {
                            Text("Simpan")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.accentForeground)
                                .padding(.horizontal, 13)
                                .frame(height: 38)
                                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(palette.accent10))
                        }
                        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.92))
                    }
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(palette.accentSoft)
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.accent10.opacity(0.40), lineWidth: 0.9))
                    )
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
                }

                // Sliding Category Tabs
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(availableCatatanCategories) { cat in
                            let active = selectedCatatanCategory == cat
                            Button {
                                Haptics.selection()
                                withAnimation(LivingMotion.liquid) {
                                    selectedCatatanCategory = cat
                                }
                            } label: {
                                Text(cat == .custom ? "Custom (\(appState.customCatatanPresets.count))" : cat.label)
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(active ? palette.accentForeground : palette.textMuted)
                                    .padding(.horizontal, 11)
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

                // Preset Chips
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
                                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                        .foregroundStyle(active ? palette.accent10 : palette.textSecondary)
                                        .padding(.leading, 11)
                                        .padding(.trailing, isCustom ? 4 : 11)
                                        .frame(height: 34)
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
                            .background(
                                Capsule()
                                    .fill(active ? palette.accentSoft : palette.elevated)
                                    .overlay(Capsule().strokeBorder(active ? palette.accent10.opacity(0.50) : palette.borderSubtle, lineWidth: 0.9))
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            // Primary Submit CTA
            Button {
                Task { await submitNow(photo) }
            } label: {
                HStack(spacing: 9) {
                    if isSubmitting {
                        ProgressView()
                            .controlSize(.small)
                            .tint(palette.accentForeground)
                    } else {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 15, weight: .bold))
                    }
                    Text(isSubmitting ? "Menyiapkan..." : "Kirim ke Tab \(appState.submitPrayer.docsTabName)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                }
                .foregroundStyle(palette.accentForeground)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(Capsule().fill(palette.accent10))
                .shadow(color: palette.accent10.opacity(0.35), radius: 14, y: 6)
            }
            .buttonStyle(TactileSpringButtonStyle())
            .disabled(isSubmitting)

            if let status = statusBanner {
                if status.isError {
                    Text(status.text)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.danger)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(palette.dangerSoft))
                } else {
                    CelebrationBurstView(palette: palette, title: status.text)
                }
            }

            Text("Foto langsung masuk ke tab \(appState.submitPrayer.docsTabName) (urut lama → baru), lalu file sementara cloud otomatis dihapus.")
                .font(.system(size: 11, design: .rounded))
                .foregroundStyle(palette.textMuted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(18)
        .noirGlassCard(palette: palette, cornerRadius: 28, tintAccent: true)
    }

    // MARK: - Helpers

    private func submitTimeDate() -> Date {
        let base = PrayerDetector.parseYMD(appState.submitTanggal)
        let parts = appState.submitWaktu.split(separator: ":")
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: base)
        comps.hour = parts.count == 2 ? Int(parts[0]) : 12
        comps.minute = parts.count == 2 ? Int(parts[1]) : 0
        return Calendar.current.date(from: comps) ?? base
    }

    private func savePhotoToGallery(_ photo: CapturedPhoto) {
        guard !photoSavedToLibrary else { return }
        let jpegData = photo.jpegData
        Task {
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else {
                Haptics.error()
                appState.showToast(.error, "Izin simpan Galeri iPhone belum diaktifkan.")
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

        let cleanCatatan = appState.submitCatatan.trimmingCharacters(in: .whitespacesAndNewlines)
        appState.enqueueBackgroundUpload(
            tanggal: appState.submitTanggal,
            waktu: appState.submitWaktu,
            prayer: appState.submitPrayer,
            catatan: cleanCatatan.isEmpty ? "Berjamaah di Masjid" : cleanCatatan,
            jpegData: photo.jpegData,
            fileName: photo.fileName,
            batchID: appState.activeBatchID
        )
        isSubmitting = false
        Haptics.success()
        appState.showToast(.info, "Mengirim ke tab \(appState.submitPrayer.docsTabName) di latar belakang...")
        withAnimation(LivingMotion.liquid) {
            appState.activeTab = .schedule
        }
    }
}

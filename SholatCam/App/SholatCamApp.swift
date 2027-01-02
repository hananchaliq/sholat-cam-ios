import SwiftUI

@main
struct SholatCamApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootContainerView()
                .environment(appState)
                .preferredColorScheme(appState.themeID.colorScheme)
        }
    }
}

private struct RootContainerView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.scenePhase) private var scenePhase

    private var palette: ThemePalette { appState.palette }

    var body: some View {
        ZStack(alignment: .top) {
            Group {
                if appState.showSplash {
                    SplashView(palette: palette) {
                        withAnimation(LivingMotion.reveal) {
                            appState.showSplash = false
                        }
                    }
                    .transition(.opacity)
                } else if !appState.isUnlocked {
                    SecurityLockView(palette: palette) {
                        withAnimation(LivingMotion.reveal) {
                            appState.isUnlocked = true
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                } else {
                    mainShell
                        .transition(.opacity)
                }
            }

            // Floating Dynamic-Island-Style Top Toast Pill
            if let toast = appState.toast {
                ToastBannerView(item: toast, palette: palette) {
                    withAnimation(LivingMotion.snap) {
                        appState.toast = nil
                    }
                }
                .padding(.top, 56)
                .transition(.move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.94)))
                .zIndex(50)
            }
        }
        .animation(LivingMotion.reveal, value: appState.showSplash)
        .animation(LivingMotion.reveal, value: appState.isUnlocked)
        .task {
            if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
                return
            }
            #if DEBUG
            if applyDebugPreviewArgumentsIfPresent() {
                await appState.refreshPrayerTimes()
                return
            }
            #endif
            appState.locationService.requestLocation()
            await appState.refreshDocsHistory(notify: false)
            await appState.refreshPrayerTimes()
        }
        .onChange(of: appState.locationService.locationInfo) { _, newLoc in
            guard newLoc != nil else { return }
            Task { await appState.refreshPrayerTimes() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                appState.flushPendingUploads()
            }
        }
    }

    #if DEBUG
    /// Supports headless Simulator UI screenshot capture in CI via launch arguments.
    private func applyDebugPreviewArgumentsIfPresent() -> Bool {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "--preview-screen"), idx + 1 < args.count else {
            return false
        }
        let target = args[idx + 1]
        appState.showSplash = false

        let today = PrayerDetector.formatDateInput(Date())
        let yesterday = PrayerDetector.shiftDate(today, byDays: -1)
        let twoDaysAgo = PrayerDetector.shiftDate(today, byDays: -2)
        appState.history = [
            today: [
                PrayerType.subuh.rawValue: PrayerHistoryEntry(sentAt: today, waktu: "04:38", source: "auto", tabTitle: "SUBUH"),
                PrayerType.dzuhur.rawValue: PrayerHistoryEntry(sentAt: today, waktu: "12:14", source: "auto", tabTitle: "DHUHUR&JUMAT"),
                PrayerType.dhuha.rawValue: PrayerHistoryEntry(sentAt: today, waktu: "07:20", source: "auto", tabTitle: "DHUHA")
            ],
            yesterday: [
                PrayerType.subuh.rawValue: PrayerHistoryEntry(sentAt: yesterday, waktu: "04:36", source: "auto", tabTitle: "SUBUH"),
                PrayerType.ashar.rawValue: PrayerHistoryEntry(sentAt: yesterday, waktu: "15:24", source: "auto", tabTitle: "ASHAR"),
                PrayerType.maghrib.rawValue: PrayerHistoryEntry(sentAt: yesterday, waktu: "18:06", source: "auto", tabTitle: "MAGRIB"),
                PrayerType.isya.rawValue: PrayerHistoryEntry(sentAt: yesterday, waktu: "19:22", source: "auto", tabTitle: "ISYA")
            ],
            twoDaysAgo: [
                PrayerType.subuh.rawValue: PrayerHistoryEntry(sentAt: twoDaysAgo, waktu: "04:35", source: "auto", tabTitle: "SUBUH"),
                PrayerType.maghrib.rawValue: PrayerHistoryEntry(sentAt: twoDaysAgo, waktu: "18:05", source: "auto", tabTitle: "MAGRIB")
            ]
        ]

        switch target {
        case "lock":
            appState.isUnlocked = false
        case "schedule":
            appState.isUnlocked = true
            appState.themeID = .emeraldSanctuary
            appState.activeTab = .schedule
        case "schedule-light":
            appState.isUnlocked = true
            appState.themeID = .porcelainCobalt
            appState.activeTab = .schedule
        case "camera":
            appState.isUnlocked = true
            appState.themeID = .emeraldSanctuary
            appState.activeTab = .camera
        case "gallery":
            appState.isUnlocked = true
            appState.themeID = .emeraldSanctuary
            appState.activeTab = .gallery
        case "submit":
            appState.isUnlocked = true
            appState.themeID = .emeraldSanctuary
            appState.activeTab = .submit
        case "settings":
            appState.isUnlocked = true
            appState.themeID = .emeraldSanctuary
            appState.activeTab = .schedule
            appState.settingsOpen = true
        default:
            return false
        }
        return true
    }
    #endif

    private var mainShell: some View {
        @Bindable var bindable = appState
        let isCameraTab = appState.activeTab == .camera

        return ZStack(alignment: .bottom) {
            if isCameraTab {
                Color.black.ignoresSafeArea()
            } else {
                NoirAmbientBackdrop(palette: palette)
            }

            // Active Screen Stack (zero scaleEffect on full ScrollViews for silky 120Hz tab switching)
            ZStack {
                ScheduleView()
                    .opacity(appState.activeTab == .schedule ? 1 : 0)
                    .allowsHitTesting(appState.activeTab == .schedule)
                    .zIndex(appState.activeTab == .schedule ? 1 : 0)

                if appState.activeTab == .camera {
                    CameraView()
                        .transition(.opacity)
                        .zIndex(2)
                }

                GalleryView()
                    .opacity(appState.activeTab == .gallery ? 1 : 0)
                    .allowsHitTesting(appState.activeTab == .gallery)
                    .zIndex(appState.activeTab == .gallery ? 1 : 0)

                SubmissionView()
                    .opacity(appState.activeTab == .submit ? 1 : 0)
                    .allowsHitTesting(appState.activeTab == .submit)
                    .zIndex(appState.activeTab == .submit ? 1 : 0)
            }
            .animation(.easeOut(duration: 0.16), value: appState.activeTab)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .top, spacing: 0) {
                if !isCameraTab {
                    floatingTopHeader
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }

            // Living iOS 27 WhatsApp / Telegram Liquid Glass Navigation Dock
            FloatingTabBar(
                activeTab: $bindable.activeTab,
                palette: palette,
                hasPhoto: appState.activePhoto != nil,
                batchCount: appState.batchItems.count
            ) {
                appState.settingsOpen = true
            }
        }
        .sheet(isPresented: $bindable.settingsOpen) {
            SettingsView()
        }
    }

    private var floatingTopHeader: some View {
        HStack(spacing: 10) {
            // Brand Identity Capsule
            HStack(spacing: 9) {
                SholatCamLogoView(palette: palette, size: 32)

                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        Text("Sholat")
                            .foregroundStyle(palette.textPrimary)
                        Text("Cam")
                            .foregroundStyle(palette.accent10)
                    }
                    .font(.system(size: 16, weight: .bold, design: .rounded))

                    HStack(spacing: 4) {
                        Circle()
                            .fill(appState.isSyncingDocs ? palette.accent10 : palette.success)
                            .frame(width: 5.5, height: 5.5)
                        Text(appState.profile.namaSiswa.isEmpty ? "Jurnal Ibadah" : appState.profile.namaSiswa)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.textMuted)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.leading, 6)
            .padding(.trailing, 13)
            .padding(.vertical, 5)
            .background(
                ZStack {
                    NoirGlassBackdropView(isDark: palette.isDark, style: palette.isDark ? .systemThinMaterialDark : .systemThinMaterialLight)
                    Capsule().fill(palette.surface30.opacity(palette.isDark ? 0.72 : 0.86))
                }
                .clipShape(Capsule())
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(palette.isDark ? 0.24 : 0.65), Color.white.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.85
                    )
            )

            Spacer(minLength: 4)

            // Live Background Upload Morphing Pill
            if !appState.pendingUploads.isEmpty {
                let uploading = appState.pendingUploads.contains { $0.isUploading }
                Button {
                    Haptics.light()
                    appState.flushPendingUploads()
                    appState.showToast(
                        .info,
                        uploading
                            ? "Mengirim \(appState.pendingUploads.count) foto di latar belakang..."
                            : "Mencoba kirim ulang \(appState.pendingUploads.count) foto tertunda..."
                    )
                } label: {
                    HStack(spacing: 6) {
                        if uploading {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(palette.accent10)
                        } else {
                            Image(systemName: "arrow.clockwise.icloud.fill")
                                .font(.system(size: 12, weight: .bold))
                        }
                        Text(uploading ? "\(appState.pendingUploads.count)" : "Retry \(appState.pendingUploads.count)")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    .foregroundStyle(palette.accent10)
                    .padding(.horizontal, 11)
                    .frame(height: 40)
                    .background(
                        Capsule()
                            .fill(palette.accent10.opacity(0.16))
                            .overlay(Capsule().strokeBorder(palette.accent10.opacity(0.42), lineWidth: 0.9))
                    )
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.92))
                .transition(.scale.combined(with: .opacity))
                .accessibilityLabel("Status unggahan latar belakang")
            }

            // Quick Docs Sync Glass Orb
            Button {
                Haptics.light()
                Task { await appState.refreshDocsHistory(notify: true) }
            } label: {
                ZStack {
                    NoirGlassBackdropView(isDark: palette.isDark, style: palette.isDark ? .systemThinMaterialDark : .systemThinMaterialLight)
                    Circle().fill(palette.surface30.opacity(palette.isDark ? 0.72 : 0.86))
                    Circle().strokeBorder(Color.white.opacity(palette.isDark ? 0.22 : 0.55), lineWidth: 0.85)
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(appState.isSyncingDocs ? palette.accent10 : palette.textPrimary)
                        .rotationEffect(.degrees(appState.isSyncingDocs ? 360 : 0))
                        .animation(
                            appState.isSyncingDocs
                                ? .linear(duration: 0.85).repeatForever(autoreverses: false)
                                : .default,
                            value: appState.isSyncingDocs
                        )
                }
                .frame(width: 40, height: 40)
                .clipShape(Circle())
            }
            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.90))
            .disabled(appState.isSyncingDocs)
            .accessibilityLabel("Sinkronkan riwayat Google Docs")
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }
}

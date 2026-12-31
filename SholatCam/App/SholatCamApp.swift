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
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                            appState.showSplash = false
                        }
                    }
                    .transition(.opacity)
                } else if !appState.isUnlocked {
                    SecurityLockView(palette: palette) {
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                            appState.isUnlocked = true
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                } else {
                    mainShell
                        .transition(.opacity)
                }
            }

            // Floating Top Toast Pill
            if let toast = appState.toast {
                ToastBannerView(item: toast, palette: palette) {
                    withAnimation(.easeOut(duration: 0.18)) {
                        appState.toast = nil
                    }
                }
                .padding(.top, 58)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(50)
            }
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: appState.showSplash)
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: appState.isUnlocked)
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
                Task { await appState.refreshDocsHistory(notify: false) }
            }
        }
    }

    #if DEBUG
    @discardableResult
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
            appState.themeID = .nocturneGold
            appState.activeTab = .schedule
        case "schedule-light":
            appState.isUnlocked = true
            appState.themeID = .porcelainCobalt
            appState.activeTab = .schedule
        case "camera":
            appState.isUnlocked = true
            appState.themeID = .nocturneGold
            appState.activeTab = .camera
        case "gallery":
            appState.isUnlocked = true
            appState.themeID = .nocturneGold
            appState.activeTab = .gallery
        case "submit":
            appState.isUnlocked = true
            appState.themeID = .nocturneGold
            appState.activeTab = .submit
        case "settings":
            appState.isUnlocked = true
            appState.themeID = .nocturneGold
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
            (isCameraTab ? Color.black : palette.base60).ignoresSafeArea()

            VStack(spacing: 0) {
                if !isCameraTab {
                    topGlassBar
                }

                // Active Screen (keep Schedule, Gallery, Submission mounted so tab switching never resets scan/upload)
                ZStack {
                    ScheduleView()
                        .opacity(appState.activeTab == .schedule ? 1 : 0)
                        .allowsHitTesting(appState.activeTab == .schedule)

                    if appState.activeTab == .camera {
                        CameraView()
                    }

                    GalleryView()
                        .opacity(appState.activeTab == .gallery ? 1 : 0)
                        .allowsHitTesting(appState.activeTab == .gallery)

                    SubmissionView()
                        .opacity(appState.activeTab == .submit ? 1 : 0)
                        .allowsHitTesting(appState.activeTab == .submit)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Native iOS Liquid Glass Tab Bar (WhatsApp / Instagram / Phone style)
            FloatingTabBar(
                activeTab: $bindable.activeTab,
                palette: palette,
                hasPhoto: appState.activePhoto != nil,
                batchCount: appState.batchItems.count
            )
        }
        .sheet(isPresented: $bindable.settingsOpen) {
            SettingsView()
        }
    }

    private var topGlassBar: some View {
        HStack(spacing: 10) {
            SholatCamLogoView(palette: palette, size: 36)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text("SholatCam")
                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)

                    Circle()
                        .fill(appState.isSyncingDocs ? palette.warning : palette.success)
                        .frame(width: 6.5, height: 6.5)
                }

                let subtitle = [appState.profile.namaSiswa, appState.profile.kelas]
                    .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                    .joined(separator: " · ")

                Text(subtitle.isEmpty ? "sholat.naan.my.id" : subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
            }

            Spacer()

            if !appState.pendingUploads.isEmpty {
                let uploading = appState.pendingUploads.contains(where: \.isUploading)
                Button {
                    Haptics.light()
                    appState.flushPendingUploads()
                } label: {
                    HStack(spacing: 5) {
                        if uploading {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(palette.accent10)
                        } else {
                            Image(systemName: "arrow.clockwise.icloud.fill")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        Text(uploading ? "Kirim (\(appState.pendingUploads.count))" : "\(appState.pendingUploads.count) Tertunda")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    .foregroundStyle(palette.accent10)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 36)
                    .background(Capsule().fill(palette.accent10.opacity(0.14)))
                    .overlay(Capsule().strokeBorder(palette.accent10.opacity(0.32), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Status unggahan latar belakang")
            }

            Button {
                appState.cycleTheme()
            } label: {
                Image(systemName: "paintpalette.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(palette.fill))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ganti tema tampilan")

            Button {
                Haptics.light()
                appState.settingsOpen = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(palette.fill))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Buka pengaturan")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(palette.surface30.opacity(palette.isDark ? 0.55 : 0.75))
                .ignoresSafeArea(edges: .top)
        )
        .overlay(alignment: .bottom) {
            Rectangle().fill(palette.separator).frame(height: 1)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

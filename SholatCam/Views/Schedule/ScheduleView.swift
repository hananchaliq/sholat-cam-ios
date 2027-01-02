import SwiftUI

struct ScheduleView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct DeleteDocsTarget: Identifiable {
        let id = UUID()
        let tanggal: String
        let readableDate: String
        let prayer: PrayerType
        let label: String
        let tabName: String
        let waktu: String?
    }

    private enum PrayerHubFilter: String, CaseIterable, Identifiable {
        case wajib = "Wajib"
        case sunnah = "Sunnah"
        case all = "Semua"
        var id: String { rawValue }
    }

    @State private var showDatePickerSheet = false
    @State private var showQiblaSheet = false
    @State private var showRecapSheet = false
    @State private var schedulingAdzan = false
    @State private var deleteTarget: DeleteDocsTarget?
    @State private var hubFilter: PrayerHubFilter = .wajib
    @Namespace private var calendarNS
    @Namespace private var filterNS

    private var palette: ThemePalette { appState.palette }
    private var todayYMD: String { PrayerDetector.formatDateInput(Date()) }

    private var scheduled: [ScheduledPrayerItem] {
        PrayerDetector.scheduledPrayers(for: appState.selectedDate)
    }

    private var wajibItems: [ScheduledPrayerItem] {
        scheduled.filter(\.isWajib)
    }

    private var sunnahItems: [ScheduledPrayerItem] {
        scheduled.filter { !$0.isWajib }
    }

    private var wajibDoneCount: Int {
        wajibItems.filter {
            PrayerDetector.recordFor(prayer: $0.prayer, on: appState.selectedDate, in: appState.history) != nil
        }.count
    }

    private var sunnahDoneCount: Int {
        sunnahItems.filter {
            PrayerDetector.recordFor(prayer: $0.prayer, on: appState.selectedDate, in: appState.history) != nil
        }.count
    }

    private var filteredItems: [ScheduledPrayerItem] {
        switch hubFilter {
        case .wajib: return wajibItems
        case .sunnah: return sunnahItems
        case .all: return scheduled
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    solarCockpitHero(proxy: proxy)
                        .staggeredEntrance(index: 0)

                    quickActionBentoStrip
                        .staggeredEntrance(index: 1)

                    weekCalendarDock
                        .staggeredEntrance(index: 2)

                    prayerTimelineSection
                        .id("wajib-section")
                        .staggeredEntrance(index: 3)

                    if wajibDoneCount >= wajibItems.count && wajibItems.count >= 5 {
                        CelebrationBurstView(
                            palette: palette,
                            title: "MasyaAllah! 5/5 Sholat Wajib Lengkap!",
                            subtitle: PrayerDetector.formatReadableIndonesianDate(appState.selectedDate)
                        )
                        .transition(.scale(scale: 0.94).combined(with: .opacity))
                    }

                    IbadahHeatmapCard(
                        history: appState.history,
                        selectedDate: appState.selectedDate,
                        palette: palette,
                        onSelectDate: { ymd in
                            withAnimation(LivingMotion.liquid) {
                                appState.selectedDate = ymd
                            }
                        },
                        onOpenRecapCard: { showRecapSheet = true }
                    )
                    .staggeredEntrance(index: 4)

                    if let msg = appState.adzanStatusMessage {
                        HStack(spacing: 8) {
                            Image(systemName: "bell.badge.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(palette.accent10)
                            Text(msg)
                                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                .foregroundStyle(palette.textSecondary)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .noirGlassCard(palette: palette, cornerRadius: 16)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 114)
            }
            .refreshable {
                await appState.refreshDocsHistory(notify: true)
                await appState.refreshPrayerTimes()
            }
            .sheet(isPresented: $showDatePickerSheet) {
                datePickerSheet
            }
            .sheet(isPresented: $showQiblaSheet) {
                QiblaCompassSheet(palette: palette)
            }
            .sheet(isPresented: $showRecapSheet) {
                RecapCardSheet(
                    history: appState.history,
                    studentName: appState.profile.namaSiswa,
                    palette: palette,
                    onSaved: { msg in
                        appState.showToast(.info, msg)
                    }
                )
            }
            .alert(
                "Hapus dari Google Docs?",
                isPresented: Binding(
                    get: { deleteTarget != nil },
                    set: { if !$0 && !appState.isDeletingDocs { deleteTarget = nil } }
                ),
                presenting: deleteTarget
            ) { target in
                Button("Batal", role: .cancel) {
                    deleteTarget = nil
                }
                Button("Hapus Permanen", role: .destructive) {
                    let pending = target
                    deleteTarget = nil
                    Task {
                        do {
                            try await appState.deletePrayerFromDocs(
                                tanggal: pending.tanggal,
                                prayer: pending.prayer,
                                waktu: pending.waktu
                            )
                        } catch {
                            Haptics.error()
                            appState.showToast(.error, error.localizedDescription)
                        }
                    }
                }
            } message: { target in
                Text(
                    "Baris \(target.label) pada \(target.readableDate) akan dihapus dari tab \(target.tabName) di Google Docs."
                )
            }
        }
    }

    // MARK: - 1. Solar Noir Studio Cockpit Hero

    private func solarCockpitHero(proxy: ScrollViewProxy) -> some View {
        Group {
            if appState.activeTab == .schedule {
                TimelineView(.periodic(from: .now, by: 1.0)) { context in
                    solarCockpitContent(now: context.date, proxy: proxy)
                }
            } else {
                solarCockpitContent(now: Date(), proxy: proxy)
            }
        }
    }

    private func solarCockpitContent(now: Date, proxy: ScrollViewProxy) -> some View {
        let nextInfo = appState.selectedDate == todayYMD ? computeNextPrayer(now: now) : nil
        let arcSnapshot = CelestialArcSnapshot.compute(now: now, times: appState.dailyTimes)
        let totalWajib = max(1, wajibItems.count)
        let progress = Double(wajibDoneCount) / Double(totalWajib)

        return VStack(spacing: 16) {
                // Top Live Telemetry Strip
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(palette.success)
                            .frame(width: 7, height: 7)
                            .shadow(color: palette.success.opacity(0.7), radius: 4)
                        Text(appState.dailyTimes.sourceLabel)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Text("\(PrayerDetector.formatTimeInput(now)) \(NotificationScheduler.localZoneLabel)")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent10)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(palette.accentSoft)
                                .overlay(Capsule().strokeBorder(palette.accent10.opacity(0.35), lineWidth: 0.85))
                        )
                }

                // Split Cockpit: Left Next-Prayer Countdown | Right Live Completion Ring
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 5) {
                        if let nextInfo {
                            HStack(spacing: 6) {
                                Text("BERIKUTNYA")
                                    .font(.system(size: 9.5, weight: .black, design: .monospaced))
                                    .tracking(1.0)
                                    .foregroundStyle(palette.accentForeground)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(Capsule().fill(palette.accent10))

                                Text(nextInfo.label)
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(1)
                            }

                            Text(nextInfo.countdown)
                                .font(.system(size: 36, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(palette.textPrimary)
                                .contentTransition(.numericText())

                            HStack(spacing: 5) {
                                Image(systemName: "clock.fill")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(palette.accent10)
                                Text("Masuk pukul \(nextInfo.time) \(NotificationScheduler.localZoneLabel)")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundStyle(palette.textMuted)
                            }
                        } else {
                            Text("ARSIP TANGGAL")
                                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                                .tracking(1.0)
                                .foregroundStyle(palette.accent10)

                            Text(PrayerDetector.formatReadableIndonesianDate(appState.selectedDate))
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(2)

                            Text("\(wajibDoneCount) wajib · \(sunnahDoneCount) sunnah tercatat")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(palette.textMuted)
                        }
                    }

                    Spacer(minLength: 4)

                    // Interactive Solar Gold Progress Ring
                    Button {
                        Haptics.light()
                        withAnimation(LivingMotion.liquid) {
                            hubFilter = .wajib
                            proxy.scrollTo("wajib-section", anchor: .top)
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .stroke(palette.fill, lineWidth: 7)

                            Circle()
                                .trim(from: 0, to: progress)
                                .stroke(
                                    AngularGradient(
                                        colors: [palette.accent10, palette.success, palette.accent10],
                                        center: .center
                                    ),
                                    style: StrokeStyle(lineWidth: 7, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .shadow(color: palette.accent10.opacity(0.42), radius: 6)
                                .animation(LivingMotion.liquid, value: progress)

                            VStack(spacing: 0) {
                                Text("\(wajibDoneCount)/\(totalWajib)")
                                    .font(.system(size: 19, weight: .black, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.textPrimary)
                                    .contentTransition(.numericText())
                                Text("WAJIB")
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .tracking(0.8)
                                    .foregroundStyle(palette.textMuted)
                            }
                        }
                        .frame(width: 82, height: 82)
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.92))
                    .accessibilityLabel("Progres sholat wajib \(wajibDoneCount) dari \(totalWajib)")
                }

                // Live Celestial Arc
                CelestialArcView(snapshot: arcSnapshot)

                // Direct Primary CTA: Open Camera Studio
                Button {
                    Haptics.medium()
                    withAnimation(LivingMotion.liquid) {
                        appState.activeTab = .camera
                    }
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "camera.shutter.button.fill")
                            .font(.system(size: 15, weight: .bold))
                        Text(nextInfo != nil ? "Dokumentasi \(nextInfo!.label) Sekarang" : "Buka Kamera SholatCam")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        Spacer(minLength: 4)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundStyle(palette.accentForeground)
                    .padding(.horizontal, 16)
                    .frame(height: 48)
                    .background(
                        Capsule()
                            .fill(palette.accent10)
                    )
                    .shadow(color: palette.accent10.opacity(0.30), radius: 12, y: 5)
                }
                .buttonStyle(TactileSpringButtonStyle())
            }
            .padding(18)
            .noirGlassCard(palette: palette, cornerRadius: 28, tintAccent: true)
        }
    }

    // MARK: - 2. Interactive Bento Action Strip (Kiblat · Adzan · Docs · Rekap)

    private var quickActionBentoStrip: some View {
        HStack(spacing: 10) {
            bentoActionTile(
                icon: "safari.fill",
                title: "Kiblat",
                subtitle: "Kompas",
                accent: palette.accent10
            ) {
                Haptics.light()
                showQiblaSheet = true
            }

            bentoActionTile(
                icon: "bell.badge.fill",
                title: schedulingAdzan ? "Set..." : "Adzan",
                subtitle: "Offline",
                accent: palette.success
            ) {
                guard !schedulingAdzan else { return }
                Haptics.light()
                schedulingAdzan = true
                Task {
                    await appState.enableLocalAdzanReminders()
                    schedulingAdzan = false
                }
            }

            bentoActionTile(
                icon: "doc.text.fill",
                title: "Docs",
                subtitle: "8 Tab",
                accent: palette.textPrimary
            ) {
                if let url = appState.googleDocsURL {
                    Haptics.light()
                    openURL(url)
                }
            }

            bentoActionTile(
                icon: "sparkles.rectangle.stack.fill",
                title: "Rekap",
                subtitle: "Story HD",
                accent: palette.accent10
            ) {
                Haptics.light()
                showRecapSheet = true
            }
        }
    }

    private func bentoActionTile(
        icon: String,
        title: String,
        subtitle: String,
        accent: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(accent.opacity(0.14)))

                VStack(spacing: 1) {
                    Text(title)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 9.5, weight: .medium, design: .rounded))
                        .foregroundStyle(palette.textMuted)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .noirGlassCard(palette: palette, cornerRadius: 20)
        }
        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.93))
    }

    // MARK: - 3. Floating Week Calendar Dock

    private var weekCalendarDock: some View {
        let week = PrayerDetector.weekDates(around: appState.selectedDate)

        return VStack(spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Text(PrayerDetector.formatMonthYear(appState.selectedDate).capitalized)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)

                    if appState.selectedDate != todayYMD {
                        Button {
                            Haptics.selection()
                            withAnimation(LivingMotion.liquid) {
                                appState.selectedDate = todayYMD
                            }
                        } label: {
                            Text("Hari Ini")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.accentForeground)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(palette.accent10))
                        }
                        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.92))
                        .transition(.scale.combined(with: .opacity))
                    }
                }

                Spacer()

                HStack(spacing: 6) {
                    calendarOrbButton(systemName: "calendar") {
                        showDatePickerSheet = true
                    }
                    calendarOrbButton(systemName: "chevron.left") {
                        Haptics.selection()
                        withAnimation(LivingMotion.liquid) {
                            appState.selectedDate = PrayerDetector.shiftDate(appState.selectedDate, byDays: -7)
                        }
                    }
                    calendarOrbButton(systemName: "chevron.right") {
                        Haptics.selection()
                        withAnimation(LivingMotion.liquid) {
                            appState.selectedDate = PrayerDetector.shiftDate(appState.selectedDate, byDays: 7)
                        }
                    }
                }
            }

            HStack(spacing: 4) {
                ForEach(week, id: \.self) { ymd in
                    let isSelected = ymd == appState.selectedDate
                    let isToday = ymd == todayYMD
                    let recordCount = appState.history[ymd]?.count ?? 0

                    Button {
                        Haptics.selection()
                        withAnimation(LivingMotion.liquid) {
                            appState.selectedDate = ymd
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Text(PrayerDetector.shortDayName(for: ymd))
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(
                                    isSelected
                                        ? palette.accentForeground
                                        : (isToday ? palette.accent10 : palette.textMuted)
                                )

                            Text("\(PrayerDetector.dayNumber(for: ymd))")
                                .font(.system(size: 15, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(isSelected ? palette.accentForeground : palette.textPrimary)

                            Circle()
                                .fill(
                                    recordCount > 0
                                        ? (isSelected ? palette.accentForeground : palette.success)
                                        : Color.clear
                                )
                                .frame(width: 5, height: 5)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(palette.accent10)
                                    .shadow(color: palette.accent10.opacity(0.35), radius: 8, y: 3)
                                    .matchedGeometryEffect(id: "selected-day-pill", in: calendarNS)
                            } else if isToday {
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .strokeBorder(palette.accent10.opacity(0.45), lineWidth: 1)
                            }
                        }
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.92))
                }
            }
        }
        .padding(14)
        .noirGlassCard(palette: palette, cornerRadius: 24)
    }

    private func calendarOrbButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(palette.textSecondary)
                .frame(width: 34, height: 34)
                .background(
                    Circle()
                        .fill(palette.elevated)
                        .overlay(Circle().strokeBorder(palette.borderSubtle, lineWidth: 0.85))
                )
        }
        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
    }

    // MARK: - 4. Living Prayer Timeline Hub

    private var prayerTimelineSection: some View {
        let nextPrayer = appState.selectedDate == todayYMD ? computeNextPrayer(now: Date()) : nil

        return VStack(alignment: .leading, spacing: 12) {
            // Section Header + Sliding Liquid Filter Capsule
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Linimasa Ibadah")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    Text("\(wajibDoneCount)/\(wajibItems.count) wajib · \(sunnahDoneCount) sunnah")
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.textMuted)
                }

                Spacer(minLength: 4)

                HStack(spacing: 2) {
                    ForEach(PrayerHubFilter.allCases) { mode in
                        let active = hubFilter == mode
                        Button {
                            Haptics.selection()
                            withAnimation(LivingMotion.liquid) {
                                hubFilter = mode
                            }
                        } label: {
                            Text(mode.rawValue)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(active ? palette.accentForeground : palette.textMuted)
                                .padding(.horizontal, 10)
                                .frame(height: 30)
                                .background {
                                    if active {
                                        Capsule()
                                            .fill(palette.accent10)
                                            .matchedGeometryEffect(id: "prayer-filter-pill", in: filterNS)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(
                    Capsule()
                        .fill(palette.surface30)
                        .overlay(Capsule().strokeBorder(palette.borderSubtle, lineWidth: 0.85))
                )
            }
            .padding(.horizontal, 2)

            // Timeline Rows
            VStack(spacing: 10) {
                ForEach(Array(filteredItems.enumerated()), id: \.element.id) { idx, item in
                    let record = PrayerDetector.recordFor(
                        prayer: item.prayer,
                        on: appState.selectedDate,
                        in: appState.history
                    )
                    let isNext = nextPrayer?.prayer == item.prayer && !(nextPrayer?.isTomorrow ?? false)
                    prayerTimelineRow(
                        item: item,
                        scheduledTime: appState.dailyTimes.time(for: item.prayer),
                        record: record,
                        isNext: isNext,
                        isLast: idx == filteredItems.count - 1
                    )
                }
            }
            .animation(LivingMotion.liquid, value: hubFilter)
        }
    }

    private func prayerTimelineRow(
        item: ScheduledPrayerItem,
        scheduledTime: String,
        record: PrayerHistoryEntry?,
        isNext: Bool,
        isLast: Bool
    ) -> some View {
        let checked = record != nil
        let isHighlighted = isNext && !checked

        return HStack(spacing: 12) {
            // Timeline Rail Indicator
            VStack(spacing: 0) {
                ZStack {
                    if isHighlighted {
                        Circle()
                            .fill(palette.accent10.opacity(0.28))
                            .frame(width: 22, height: 22)
                    }
                    Circle()
                        .fill(checked ? palette.success : (isHighlighted ? palette.accent10 : palette.elevated))
                        .frame(width: 11, height: 11)
                        .overlay(
                            Circle()
                                .strokeBorder(checked ? palette.success : (isHighlighted ? palette.accent10 : palette.borderStrong), lineWidth: 1.5)
                        )
                }
                .frame(width: 22, height: 22)

                if !isLast {
                    Rectangle()
                        .fill(checked ? palette.success.opacity(0.45) : palette.borderSubtle)
                        .frame(width: 1.5)
                        .frame(maxHeight: .infinity)
                        .padding(.top, 4)
                }
            }
            .frame(width: 22)

            // Main Glass Prayer Row Card
            HStack(spacing: 11) {
                // Time Badge
                VStack(spacing: 1) {
                    Text(scheduledTime)
                        .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(isHighlighted ? palette.accentForeground : palette.textPrimary)
                    Text(NotificationScheduler.localZoneLabel)
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(isHighlighted ? palette.accentForeground.opacity(0.78) : palette.textMuted)
                }
                .frame(width: 54, height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(isHighlighted ? palette.accent10 : palette.elevated)
                )

                // Tappable Metadata
                Button {
                    appState.togglePrayerRecord(
                        tanggal: appState.selectedDate,
                        prayer: item.prayer,
                        waktu: scheduledTime,
                        checked: !checked
                    )
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(item.label)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.textPrimary)

                            if isHighlighted {
                                Text("NEXT")
                                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(palette.accentForeground)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(palette.accent10))
                            } else if !item.isWajib {
                                Text("SUNNAH")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(palette.textMuted)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(palette.fill))
                            }
                        }

                        if let record {
                            let timeSuffix = (record.waktu != "--:--" && !record.waktu.isEmpty) ? " · \(record.waktu)" : ""
                            HStack(spacing: 4) {
                                Image(systemName: record.source == "auto" ? "checkmark.icloud.fill" : "checkmark.circle.fill")
                                    .font(.system(size: 10.5))
                                Text(record.source == "auto" ? "Docs\(timeSuffix)" : "Manual")
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            }
                            .foregroundStyle(palette.success)
                        } else {
                            Text(item.isWajib ? "Ketuk untuk tandai atau foto" : "Ibadah sunnah")
                                .font(.system(size: 11.5, design: .rounded))
                                .foregroundStyle(palette.textMuted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                // Right Tactile Actions
                HStack(spacing: 6) {
                    if let record, record.source == "auto" {
                        Button {
                            Haptics.warning()
                            let cleanTime = (record.waktu.isEmpty || record.waktu == "--:--") ? nil : record.waktu
                            deleteTarget = DeleteDocsTarget(
                                tanggal: appState.selectedDate,
                                readableDate: PrayerDetector.formatReadableIndonesianDate(appState.selectedDate),
                                prayer: item.prayer,
                                label: item.label,
                                tabName: item.prayer.docsTabName,
                                waktu: cleanTime
                            )
                        } label: {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.danger)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(palette.dangerSoft))
                        }
                        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
                        .disabled(appState.isDeletingDocs)
                        .accessibilityLabel("Hapus \(item.label) dari Google Docs")
                    }

                    if !checked && appState.selectedDate == todayYMD {
                        Button {
                            Haptics.light()
                            withAnimation(LivingMotion.liquid) {
                                appState.activeTab = .camera
                            }
                        } label: {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(isHighlighted ? palette.accent10 : palette.textSecondary)
                                .frame(width: 36, height: 36)
                                .background(
                                    Circle()
                                        .fill(isHighlighted ? palette.accentSoft : palette.elevated)
                                        .overlay(
                                            Circle().strokeBorder(
                                                isHighlighted ? palette.accent10.opacity(0.45) : palette.borderSubtle,
                                                lineWidth: 0.9
                                            )
                                        )
                                )
                        }
                        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
                        .accessibilityLabel("Foto \(item.label)")
                    }

                    Button {
                        appState.togglePrayerRecord(
                            tanggal: appState.selectedDate,
                            prayer: item.prayer,
                            waktu: scheduledTime,
                            checked: !checked
                        )
                    } label: {
                        ZStack {
                            Circle()
                                .fill(checked ? palette.success : Color.clear)
                                .overlay(
                                    Circle().strokeBorder(
                                        checked ? palette.success : (isHighlighted ? palette.accent10 : palette.borderStrong),
                                        lineWidth: 2
                                    )
                                )
                            if checked {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 12.5, weight: .black))
                                    .foregroundStyle(palette.successForeground)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .frame(width: 30, height: 30)
                        .scaleEffect(checked ? 1.0 : 0.92)
                        .animation(LivingMotion.bouncy, value: checked)
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.86))
                    .frame(width: 36, height: 36)
                    .accessibilityLabel(checked ? "Batalkan \(item.label)" : "Tandai \(item.label) selesai")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .noirGlassCard(palette: palette, cornerRadius: 20, tintAccent: isHighlighted)
        }
    }

    // MARK: - Date Picker Sheet

    private var datePickerSheet: some View {
        NavigationStack {
            VStack {
                DatePicker(
                    "Pilih Tanggal",
                    selection: Binding(
                        get: { PrayerDetector.parseYMD(appState.selectedDate) },
                        set: { appState.selectedDate = PrayerDetector.formatDateInput($0) }
                    ),
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .tint(palette.accent10)
                .padding()

                Spacer()
            }
            .background(palette.base60.ignoresSafeArea())
            .navigationTitle("Pilih Tanggal Jurnal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Selesai") {
                        showDatePickerSheet = false
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(palette.accent10)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - Countdown Calculation

    private struct NextPrayerDisplay {
        let prayer: PrayerType
        let label: String
        let time: String
        let countdown: String
        let isTomorrow: Bool
    }

    private func computeNextPrayer(now: Date) -> NextPrayerDisplay? {
        let cal = Calendar.current
        let comps = cal.dateComponents([.hour, .minute, .second], from: now)
        let nowSec = (comps.hour ?? 0) * 3600 + (comps.minute ?? 0) * 60 + (comps.second ?? 0)

        for item in wajibItems {
            let raw = appState.dailyTimes.time(for: item.prayer)
            let parts = raw.split(separator: ":")
            guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { continue }
            let targetSec = h * 3600 + m * 60
            if targetSec > nowSec {
                let diff = targetSec - nowSec
                return NextPrayerDisplay(
                    prayer: item.prayer,
                    label: item.label,
                    time: raw,
                    countdown: String(format: "%02d:%02d:%02d", diff / 3600, (diff % 3600) / 60, diff % 60),
                    isTomorrow: false
                )
            }
        }

        guard let subuh = wajibItems.first else { return nil }
        let raw = appState.dailyTimes.time(for: subuh.prayer)
        let parts = raw.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
        let diff = 86_400 - nowSec + h * 3600 + m * 60
        return NextPrayerDisplay(
            prayer: subuh.prayer,
            label: "\(subuh.label) Besok",
            time: raw,
            countdown: String(format: "%02d:%02d:%02d", diff / 3600, (diff % 3600) / 60, diff % 60),
            isTomorrow: true
        )
    }
}

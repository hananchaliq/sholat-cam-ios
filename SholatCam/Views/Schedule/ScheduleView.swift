import SwiftUI

struct ScheduleView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openURL) private var openURL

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

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 18) {
                    headerRow
                    heroTimepieceCard
                    weekCalendarRibbon
                    prayerHubSection
                        .id("wajib-section")
                    if wajibDoneCount >= wajibItems.count && wajibItems.count >= 5 {
                        CelebrationBurstView(
                            palette: palette,
                            title: "MasyaAllah! 5/5 Sholat Wajib Lengkap!",
                            subtitle: PrayerDetector.formatReadableIndonesianDate(appState.selectedDate)
                        )
                    }
                    IbadahHeatmapCard(
                        history: appState.history,
                        selectedDate: appState.selectedDate,
                        palette: palette,
                        onSelectDate: { ymd in
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                                appState.selectedDate = ymd
                            }
                        },
                        onOpenRecapCard: { showRecapSheet = true }
                    )
                    docsAndAdzanCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 108)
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
                let timePart: String = {
                    guard let w = target.waktu, !w.isEmpty, w != "--:--" else { return "" }
                    return " pukul \(w)"
                }()
                Text("Baris \(target.label) (\(target.readableDate)\(timePart)) di tab \(target.tabName) beserta fotonya akan dihapus permanen. Nomor urut (1, 2, 3...) & lebar kolom tabel dirapikan otomatis.")
            }
            .onAppear {
                #if DEBUG
                let args = ProcessInfo.processInfo.arguments
                if args.contains("--preview-scroll-wajib") || args.contains("--preview-delete-confirm") {
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        proxy.scrollTo("wajib-section", anchor: .top)
                        if args.contains("--preview-delete-confirm") && deleteTarget == nil {
                            try? await Task.sleep(nanoseconds: 250_000_000)
                            deleteTarget = DeleteDocsTarget(
                                tanggal: appState.selectedDate,
                                readableDate: PrayerDetector.formatReadableIndonesianDate(appState.selectedDate),
                                prayer: .dzuhur,
                                label: "Dzuhur",
                                tabName: "DHUHUR&JUMAT",
                                waktu: "12:14"
                            )
                        }
                    }
                }
                #endif
            }
            .task(id: appState.selectedDate) {
                await appState.refreshPrayerTimes(for: appState.selectedDate)
            }
        }
    }

    private var headerRow: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Jadwal Ibadah")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text("\(appState.totalDocsRecords) catatan tersimpan di 8 tab Docs")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.textMuted)
            }

            Spacer()

            Button {
                Haptics.light()
                Task { await appState.refreshDocsHistory(notify: true) }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 12, weight: .bold))
                        .rotationEffect(.degrees(appState.isSyncingDocs ? 360 : 0))
                        .animation(
                            appState.isSyncingDocs
                                ? .linear(duration: 0.9).repeatForever(autoreverses: false)
                                : .default,
                            value: appState.isSyncingDocs
                        )
                    Text(appState.isSyncingDocs ? "Sync..." : "Sync Docs")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 13)
                .frame(minHeight: 38)
                .background(
                    Capsule()
                        .fill(palette.surface30)
                        .overlay(Capsule().strokeBorder(palette.borderSubtle, lineWidth: 1))
                )
            }
            .buttonStyle(.plain)
            .disabled(appState.isSyncingDocs)
        }
        .padding(.horizontal, 2)
    }

    private var heroTimepieceCard: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let now = context.date
            let nextInfo = appState.selectedDate == todayYMD ? computeNextPrayer(now: now) : nil
            let arcSnapshot = CelestialArcSnapshot.compute(now: now, times: appState.dailyTimes)

            VStack(alignment: .leading, spacing: 16) {
                // Top Telemetry Row
                HStack(spacing: 8) {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(Color(hex: 0x34D399))
                            .frame(width: 7, height: 7)
                        Text(appState.dailyTimes.sourceLabel)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.85))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Button {
                        Haptics.light()
                        showQiblaSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "safari.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.accent10)
                            Text("Kiblat")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.12))
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.20), lineWidth: 1))
                        )
                    }
                    .buttonStyle(.plain)

                    Text("\(PrayerDetector.formatTimeInput(now)) \(NotificationScheduler.localZoneLabel)")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.10))
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
                        )
                }
                .padding(.bottom, 10)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)
                }

                // Orbital Solar Cockpit Section
                let pct = wajibItems.isEmpty ? 0.0 : Double(wajibDoneCount) / Double(wajibItems.count)
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let nextInfo {
                            Text("Berikutnya · \(nextInfo.time) \(NotificationScheduler.localZoneLabel)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.accent10)

                            Text(nextInfo.label)
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)

                            Text(nextInfo.countdown)
                                .font(.system(size: 38, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                                .monospacedDigit()
                                .contentTransition(.numericText())
                        } else {
                            Text("Arsip Jurnal Google Docs")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.accent10)

                            Text(
                                wajibDoneCount == wajibItems.count
                                    ? "5 Waktu Lengkap"
                                    : "\(wajibDoneCount)/\(wajibItems.count) Wajib"
                            )
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        }

                        Text(PrayerDetector.formatReadableIndonesianDate(appState.selectedDate))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.60))
                    }

                    Spacer(minLength: 4)

                    // Live Animated Orbital Progress Ring
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.10), lineWidth: 7)

                        Circle()
                            .trim(from: 0, to: max(0.04, pct))
                            .stroke(
                                AngularGradient(
                                    colors: [palette.accent10, palette.success, palette.accent10],
                                    center: .center
                                ),
                                style: StrokeStyle(lineWidth: 7, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(.spring(response: 0.55, dampingFraction: 0.8), value: pct)

                        VStack(spacing: 1) {
                            Text("\(wajibDoneCount)/\(wajibItems.count)")
                                .font(.system(size: 16, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                                .monospacedDigit()
                            Text("WAJIB")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(palette.accent10)
                        }
                    }
                    .frame(width: 78, height: 78)
                }

                // Celestial Solar / Lunar Trajectory Arc
                CelestialArcView(snapshot: arcSnapshot)

                // 5-Segment Horizontal Wajib Meter + 3 Sunnah Chips
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Progres Sholat Wajib")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.86))
                        Spacer()
                        Text("\(wajibDoneCount)/\(wajibItems.count)")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }

                    HStack(spacing: 6) {
                        ForEach(wajibItems) { item in
                            let done = PrayerDetector.recordFor(
                                prayer: item.prayer,
                                on: appState.selectedDate,
                                in: appState.history
                            ) != nil
                            let isNext = nextInfo?.prayer == item.prayer && !(nextInfo?.isTomorrow ?? false)

                            VStack(spacing: 6) {
                                Capsule()
                                    .fill(done ? Color(hex: 0x34D399) : Color.white.opacity(0.16))
                                    .frame(height: 7)
                                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: done)

                                Text(item.prayer.shortLabel)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(
                                        done
                                            ? Color(hex: 0x6EE7B7)
                                            : isNext ? .white : Color.white.opacity(0.55)
                                    )
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }

                    Divider().overlay(Color.white.opacity(0.12))

                    HStack(spacing: 6) {
                        Text("Sunnah:")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.58))

                        ForEach(sunnahItems) { item in
                            let done = PrayerDetector.recordFor(
                                prayer: item.prayer,
                                on: appState.selectedDate,
                                in: appState.history
                            ) != nil
                            HStack(spacing: 3) {
                                if done {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9, weight: .bold))
                                }
                                Text(item.prayer.shortLabel)
                                    .font(.system(size: 10.5, weight: .semibold))
                            }
                            .foregroundStyle(done ? Color(hex: 0xA7F3D0) : Color.white.opacity(0.75))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(done ? Color(hex: 0x34D399).opacity(0.22) : Color.white.opacity(0.08))
                            )
                        }
                    }
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white.opacity(0.055))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                        )
                )

                // Primary 10%-Accent CTA
                Button {
                    Haptics.medium()
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        appState.activeTab = .camera
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 14, weight: .bold))
                        Text(nextInfo.map { "Foto \($0.label)" } ?? "Ambil Foto Sholat")
                            .font(.system(size: 14.5, weight: .bold))
                    }
                    .foregroundStyle(palette.accentForeground)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(palette.accent10)
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(20)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(palette.heroGradient)

                    // Sky-Aware Atmospheric Radial Tint
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(
                            RadialGradient(
                                colors: [arcSnapshot.phase.tintColor, Color.clear],
                                center: UnitPoint(x: 0.88, y: 0.08),
                                startRadius: 12,
                                endRadius: 260
                            )
                        )

                    // Architectural subtle grid overlay
                    Canvas { ctx, size in
                        let step: CGFloat = 42
                        var path = Path()
                        stride(from: step, to: size.width, by: step).forEach { x in
                            path.move(to: CGPoint(x: x, y: 0))
                            path.addLine(to: CGPoint(x: x, y: size.height))
                        }
                        stride(from: step, to: size.height, by: step).forEach { y in
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: size.width, y: y))
                        }
                        ctx.stroke(path, with: .color(.white.opacity(0.055)), lineWidth: 0.8)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(palette.heroBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(palette.isDark ? 0.35 : 0.14), radius: 20, y: 10)
        }
    }

    private var weekCalendarRibbon: some View {
        let week = PrayerDetector.weekDates(around: appState.selectedDate)

        return VStack(spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Text(PrayerDetector.formatMonthYear(appState.selectedDate).capitalized)
                        .font(.system(size: 15.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)

                    if appState.selectedDate != todayYMD {
                        Button {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                appState.selectedDate = todayYMD
                            }
                        } label: {
                            Text("Hari Ini")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.accent10)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(palette.accentSoft))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                HStack(spacing: 6) {
                    calendarIconButton(systemName: "calendar") {
                        showDatePickerSheet = true
                    }
                    calendarIconButton(systemName: "chevron.left") {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            appState.selectedDate = PrayerDetector.shiftDate(appState.selectedDate, byDays: -7)
                        }
                    }
                    calendarIconButton(systemName: "chevron.right") {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            appState.selectedDate = PrayerDetector.shiftDate(appState.selectedDate, byDays: 7)
                        }
                    }
                }
            }

            HStack(spacing: 5) {
                ForEach(week, id: \.self) { ymd in
                    let isSelected = ymd == appState.selectedDate
                    let isToday = ymd == todayYMD
                    let recordCount = appState.history[ymd]?.count ?? 0

                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            appState.selectedDate = ymd
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Text(PrayerDetector.shortDayName(for: ymd))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(
                                    isSelected
                                        ? palette.accentForeground
                                        : isToday ? palette.accent10 : palette.textMuted
                                )

                            Text("\(PrayerDetector.dayNumber(for: ymd))")
                                .font(.system(size: 15, weight: .bold, design: .monospaced))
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
                        .frame(height: 62)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(palette.accent10)
                                    .matchedGeometryEffect(id: "week-day-pill", in: calendarNS)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
        .gesture(
            DragGesture(minimumDistance: 28, coordinateSpace: .local)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    Haptics.selection()
                    let delta = value.translation.width < 0 ? 7 : -7
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        appState.selectedDate = PrayerDetector.shiftDate(appState.selectedDate, byDays: delta)
                    }
                }
        )
    }

    private func calendarIconButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
                .frame(width: 34, height: 34)
                .background(Circle().fill(palette.fill))
        }
        .buttonStyle(.plain)
    }

    private var displayedHubItems: [ScheduledPrayerItem] {
        switch hubFilter {
        case .wajib: return wajibItems
        case .sunnah: return sunnahItems
        case .all: return scheduled
        }
    }

    private var prayerHubSection: some View {
        let nextPrayer = appState.selectedDate == todayYMD ? computeNextPrayer(now: Date()) : nil

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                // Sliding Segmented Filter (Wajib | Sunnah | Semua)
                HStack(spacing: 3) {
                    ForEach(PrayerHubFilter.allCases) { filter in
                        let selected = hubFilter == filter
                        let badgeCount: String = {
                            switch filter {
                            case .wajib: return "\(wajibDoneCount)/\(wajibItems.count)"
                            case .sunnah: return "\(sunnahDoneCount)/\(sunnahItems.count)"
                            case .all: return "\(wajibDoneCount + sunnahDoneCount)/\(scheduled.count)"
                            }
                        }()

                        Button {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                                hubFilter = filter
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(filter.rawValue)
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                Text(badgeCount)
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .opacity(selected ? 0.9 : 0.65)
                            }
                            .foregroundStyle(selected ? palette.accentForeground : palette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background {
                                if selected {
                                    Capsule()
                                        .fill(palette.accent10)
                                        .matchedGeometryEffect(id: "prayer-hub-segment", in: filterNS)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(
                    Capsule()
                        .fill(palette.surface30)
                        .overlay(Capsule().strokeBorder(palette.borderSubtle, lineWidth: 1))
                )
            }

            // Kinetic Prayer Card Stack
            VStack(spacing: 10) {
                ForEach(displayedHubItems) { item in
                    let record = PrayerDetector.recordFor(
                        prayer: item.prayer,
                        on: appState.selectedDate,
                        in: appState.history
                    )
                    let isNext = nextPrayer?.prayer == item.prayer && !(nextPrayer?.isTomorrow ?? false)
                    prayerKineticCard(
                        item: item,
                        scheduledTime: appState.dailyTimes.time(for: item.prayer),
                        record: record,
                        isNext: isNext
                    )
                }
            }
            .animation(.spring(response: 0.36, dampingFraction: 0.82), value: hubFilter)
        }
    }

    private func prayerKineticCard(
        item: ScheduledPrayerItem,
        scheduledTime: String,
        record: PrayerHistoryEntry?,
        isNext: Bool
    ) -> some View {
        let checked = record != nil
        let isHighlighted = isNext && !checked

        return HStack(spacing: 12) {
            // Left Time Pill
            VStack(spacing: 2) {
                Text(scheduledTime)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(isHighlighted ? palette.accentForeground : palette.textPrimary)
                Text(NotificationScheduler.localZoneLabel)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(isHighlighted ? palette.accentForeground.opacity(0.8) : palette.textMuted)
            }
            .frame(width: 56, height: 48)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(isHighlighted ? palette.accent10 : palette.elevated)
            )

            // Center Metadata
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
                            .font(.system(size: 15.5, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.textPrimary)

                        if isHighlighted {
                            Text("NEXT")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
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
                        Text(record.source == "auto" ? "Tercatat di Docs\(timeSuffix)" : "Ditandai manual")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.success)
                    } else {
                        Text(item.isWajib ? "Ketuk centang atau kamera" : "Ibadah pelengkap")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.textMuted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Right Actions
            HStack(spacing: 8) {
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
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.danger)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(palette.dangerSoft))
                    }
                    .buttonStyle(.plain)
                    .disabled(appState.isDeletingDocs)
                    .accessibilityLabel("Hapus \(item.label) dari Google Docs")
                }

                if !checked && appState.selectedDate == todayYMD {
                    Button {
                        Haptics.light()
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                            appState.activeTab = .camera
                        }
                    } label: {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(isHighlighted ? palette.accent10 : palette.textSecondary)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(isHighlighted ? palette.accentSoft : palette.fill))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ambil foto \(item.label)")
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
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(palette.successForeground)
                        }
                    }
                    .frame(width: 30, height: 30)
                    .scaleEffect(checked ? 1.0 : 0.94)
                    .animation(.spring(response: 0.28, dampingFraction: 0.72), value: checked)
                }
                .buttonStyle(.plain)
                .frame(width: 38, height: 38)
                .accessibilityLabel(checked ? "Batalkan \(item.label)" : "Tandai \(item.label) selesai")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            isHighlighted ? palette.accent10.opacity(0.45) : palette.borderSubtle,
                            lineWidth: isHighlighted ? 1.4 : 1
                        )
                )
        )
    }

    private var docsAndAdzanCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .frame(width: 38, height: 38)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.fill))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Jurnal Google Docs & Adzan")
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    Text("8 tab aktif · pengingat adzan lokal offline iOS")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.textMuted)
                }
            }

            HStack(spacing: 10) {
                if let url = appState.googleDocsURL {
                    Button {
                        Haptics.light()
                        openURL(url)
                    } label: {
                        HStack(spacing: 6) {
                            Text("Buka Docs")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(palette.base60)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    guard !schedulingAdzan else { return }
                    schedulingAdzan = true
                    Task {
                        await appState.enableLocalAdzanReminders()
                        schedulingAdzan = false
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "bell.badge.fill")
                            .foregroundStyle(palette.accent10)
                        Text(schedulingAdzan ? "Memproses..." : "Notif Adzan")
                    }
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(palette.base60)
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
                .disabled(schedulingAdzan)
            }

            if let msg = appState.adzanStatusMessage {
                Text(msg)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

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
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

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

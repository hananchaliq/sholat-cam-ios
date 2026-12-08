import SwiftUI

struct MissingPrayerTemplatesCard: View {
    let history: PrayerHistoryMap
    let dailyTimes: DailyPrayerTimes
    let palette: ThemePalette
    let activeTemplateID: String?
    let onSelectTemplate: @MainActor (MissingPrayerSlot) -> Void
    let onClearTemplate: @MainActor () -> Void

    @State private var sortOrder: MissingPrayerOrder = .newest
    @State private var manualFilter: MissingPrayerFilter?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        // Re-evaluate automatically at minute boundaries so today's entered prayer windows appear smoothly
        TimelineView(.periodic(from: .now, by: 60.0)) { ctx in
            let now = ctx.date
            let allSlots = MissingPrayerTemplates.computeMissingSlots(
                history: history,
                now: now,
                dailyTimes: dailyTimes,
                order: sortOrder
            )
            let counts = MissingPrayerTemplates.countByFilter(allSlots)
            let activeWindow = MissingPrayerTemplates.currentActiveWajibPrayer(for: now, dailyTimes: dailyTimes)
            let defaultFilter = MissingPrayerTemplates.resolveDefaultFilter(
                for: now,
                dailyTimes: dailyTimes,
                slots: allSlots
            )
            let selectedFilter = manualFilter ?? defaultFilter
            let visibleSlots: [MissingPrayerSlot] = {
                guard let targetPrayer = selectedFilter.canonicalPrayer else { return allSlots }
                return allSlots.filter { $0.canonicalPrayer == targetPrayer }
            }()
            let activeSlot = allSlots.first { $0.id == activeTemplateID }

            VStack(spacing: 0) {
                headerRow(totalCount: allSlots.count)

                Rectangle().fill(palette.separator).frame(height: 1)

                if allSlots.isEmpty {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(palette.success)
                        Text("Semua sholat wajib sejak 6 Nov sampai sekarang sudah tercatat di Google Docs.")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.success)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                } else {
                    VStack(alignment: .leading, spacing: 11) {
                        filterStrip(
                            counts: counts,
                            selectedFilter: selectedFilter,
                            activeWindow: activeWindow
                        )

                        if let activeSlot {
                            activeBanner(slot: activeSlot)
                        }

                        if visibleSlots.isEmpty {
                            HStack(spacing: 6) {
                                Text("Tidak ada jadwal tertinggal di filter ini.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(palette.textMuted)
                                Button("Lihat Semua (\(allSlots.count))") {
                                    Haptics.selection()
                                    manualFilter = .all
                                }
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(palette.accent10)
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(palette.base60)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                    )
                            )
                        } else {
                            let rowCount = (visibleSlots.count + 1) / 2
                            let gridHeight = min(230, CGFloat(max(1, rowCount)) * 66)
                            ScrollView(.vertical, showsIndicators: true) {
                                LazyVGrid(columns: gridColumns, spacing: 8) {
                                    ForEach(visibleSlots) { slot in
                                        slotChip(slot: slot, isSelected: slot.id == activeTemplateID)
                                    }
                                }
                                .padding(.vertical, 1)
                            }
                            .frame(height: gridHeight)
                        }
                    }
                    .padding(14)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(palette.surface30)
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(palette.borderSubtle, lineWidth: 1)
                    )
            )
        }
    }

    private func headerRow(totalCount: Int) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(palette.accent10)
                .frame(width: 36, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(palette.accentSoft)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("Template Waktu Tertinggal")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)

                    Text(totalCount == 0 ? "Lengkap" : "\(totalCount) belum")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(totalCount == 0 ? palette.success : palette.accent10)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(totalCount == 0 ? palette.successSoft : palette.accentSoft)
                        )
                }

                Text("6 Nov – Hari Ini · tap shortcut untuk atur jam & tanggal kamera otomatis.")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textMuted)
            }

            Spacer(minLength: 4)

            if totalCount > 1 {
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        sortOrder = (sortOrder == .newest) ? .oldest : .newest
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 10, weight: .bold))
                        Text(sortOrder == .newest ? "Terbaru" : "6 Nov")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 9)
                    .frame(height: 32)
                    .background(
                        Capsule()
                            .fill(palette.base60)
                            .overlay(Capsule().strokeBorder(palette.borderSubtle, lineWidth: 1))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
    }

    private func filterStrip(
        counts: [MissingPrayerFilter: Int],
        selectedFilter: MissingPrayerFilter,
        activeWindow: PrayerType
    ) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(MissingPrayerFilter.allCases) { filter in
                    let isSelected = (filter == selectedFilter)
                    let count = counts[filter] ?? 0
                    let isCurrentWindow = (filter.canonicalPrayer == activeWindow)

                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            manualFilter = filter
                        }
                    } label: {
                        HStack(spacing: 5) {
                            if isCurrentWindow {
                                Circle()
                                    .fill(isSelected ? palette.accentForeground : palette.accent10)
                                    .frame(width: 5, height: 5)
                            }
                            Text(filter.label)
                                .font(.system(size: 11, weight: .bold))
                            Text("\(count)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .opacity(isSelected ? 0.9 : 0.65)
                        }
                        .foregroundStyle(isSelected ? palette.accentForeground : palette.textSecondary)
                        .padding(.horizontal, 11)
                        .frame(height: 34)
                        .background {
                            Capsule()
                                .fill(isSelected ? palette.accent10 : palette.base60)
                                .overlay(
                                    Capsule().strokeBorder(
                                        isSelected ? palette.accent10 : palette.borderSubtle,
                                        lineWidth: 1
                                    )
                                )
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func activeBanner(slot: MissingPrayerSlot) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Shortcut aktif · Tab \(slot.docsTab)")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(palette.accent10)
                Text("\(slot.shortDateLabel) · \(slot.label) (\(slot.suggestedTime))")
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.textPrimary)
            }

            Spacer()

            Button {
                Haptics.light()
                onClearTemplate()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 10, weight: .bold))
                    Text("Reset")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 9)
                .frame(height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.surface30)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.accentSoft)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(palette.accent10.opacity(0.45), lineWidth: 1)
                )
        )
    }

    private func slotChip(slot: MissingPrayerSlot, isSelected: Bool) -> some View {
        Button {
            Haptics.selection()
            onSelectTemplate(slot)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Text(slot.shortDateLabel)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 2)

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.accent10)
                    } else if slot.isToday {
                        Text("Hari Ini")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(palette.accent10)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(palette.accentSoft))
                    }
                }

                HStack(spacing: 4) {
                    Text(slot.label)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isSelected ? palette.accent10 : palette.textSecondary)
                        .lineLimit(1)

                    Spacer(minLength: 2)

                    Text(slot.suggestedTime)
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(palette.surface30)
                        )
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(isSelected ? palette.accentSoft : palette.base60)
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(
                                isSelected ? palette.accent10 : palette.borderSubtle,
                                lineWidth: isSelected ? 1.4 : 1
                            )
                    )
            }
        }
        .buttonStyle(.plain)
    }
}

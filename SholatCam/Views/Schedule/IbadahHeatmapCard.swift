import SwiftUI

struct IbadahHeatmapCard: View {
    let history: PrayerHistoryMap
    let selectedDate: String
    let palette: ThemePalette
    let onSelectDate: (String) -> Void
    let onOpenRecapCard: () -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        let summary = IbadahAnalytics.compute(history: history)
        let visibleCells = Array(summary.cells.suffix(35))

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Peta Istiqomah & Streak")
                        .font(.system(size: 15.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    Text("Ketuk tanggal mana pun untuk langsung cek atau lengkapi")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.textMuted)
                }

                Spacer(minLength: 4)

                Button {
                    Haptics.light()
                    onOpenRecapCard()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .bold))
                        Text("Kartu Rekap")
                            .font(.system(size: 11.5, weight: .bold))
                    }
                    .foregroundStyle(palette.accent10)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(
                        Capsule()
                            .fill(palette.accentSoft)
                            .overlay(Capsule().strokeBorder(palette.accent10.opacity(0.42), lineWidth: 1))
                    )
                }
                .buttonStyle(.plain)
            }

            // Unified 3-Metric Obsidian Strip (Hairline Divided)
            HStack(spacing: 0) {
                metricBox(
                    icon: "flame.fill",
                    iconColor: palette.accent10,
                    title: "STREAK",
                    value: "\(summary.currentStreak)",
                    unit: "hari"
                )
                Rectangle()
                    .fill(palette.separator)
                    .frame(width: 0.5)
                    .padding(.vertical, 8)
                metricBox(
                    icon: "trophy.fill",
                    iconColor: palette.success,
                    title: "TERPANJANG",
                    value: "\(summary.longestStreak)",
                    unit: "hari"
                )
                Rectangle()
                    .fill(palette.separator)
                    .frame(width: 0.5)
                    .padding(.vertical, 8)
                metricBox(
                    icon: "sparkles",
                    iconColor: palette.accent10,
                    title: "WAJIB",
                    value: "\(summary.completionPct)%",
                    unit: "\(summary.perfectDays) full"
                )
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(palette.base60)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(palette.borderSubtle, lineWidth: 1)
                    )
            )

            // Interactive 7-Column Heatmap Grid
            VStack(spacing: 10) {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(visibleCells) { cell in
                        let isSelected = cell.date == selectedDate
                        Button {
                            Haptics.selection()
                            onSelectDate(cell.date)
                        } label: {
                            ZStack(alignment: .topTrailing) {
                                Text("\(cell.dayNum)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(cellTextColor(for: cell.intensity))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 34)
                                    .background(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(cellFillColor(for: cell.intensity))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                    .strokeBorder(
                                                        isSelected ? palette.accent10 : cellBorderColor(for: cell.intensity),
                                                        lineWidth: isSelected ? 2 : 1
                                                    )
                                            )
                                    )

                                if cell.isToday {
                                    Circle()
                                        .fill(palette.accent10)
                                        .frame(width: 6, height: 6)
                                        .offset(x: -3, y: 3)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(cell.dayNum) \(cell.monthShort): \(cell.wajibDone) dari 5 sholat wajib")
                    }
                }

                HStack {
                    Text(
                        visibleCells.first.map { "\($0.dayNum) \($0.monthShort) – Hari ini" } ?? "6 Nov – Hari ini"
                    )
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(palette.textMuted)

                    Spacer()

                    HStack(spacing: 4) {
                        Text("0/5")
                        ForEach([0, 1, 3, 4], id: \.self) { lvl in
                            RoundedRectangle(cornerRadius: 3)
                                .fill(cellFillColor(for: lvl))
                                .frame(width: 10, height: 10)
                        }
                        Text("5/5")
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(palette.textMuted)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(palette.base60)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(palette.borderSubtle, lineWidth: 1)
                    )
            )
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

    private func metricBox(icon: String, iconColor: Color, title: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(iconColor)
                Text(title)
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                    .contentTransition(.numericText())
                Text(unit)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 10)
    }

    private func cellFillColor(for intensity: Int) -> Color {
        switch intensity {
        case 0: return palette.fill
        case 1: return palette.accent10.opacity(0.22)
        case 2: return palette.accent10.opacity(0.45)
        case 3: return palette.accent10.opacity(0.76)
        default: return palette.success
        }
    }

    private func cellBorderColor(for intensity: Int) -> Color {
        switch intensity {
        case 0: return palette.borderSubtle
        case 1...3: return palette.accent10.opacity(0.45)
        default: return palette.success
        }
    }

    private func cellTextColor(for intensity: Int) -> Color {
        switch intensity {
        case 0: return palette.textMuted
        case 1...2: return palette.textPrimary
        case 3: return palette.accentForeground
        default: return palette.successForeground
        }
    }
}

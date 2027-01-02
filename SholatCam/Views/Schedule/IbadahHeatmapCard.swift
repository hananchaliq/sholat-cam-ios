import SwiftUI

struct IbadahHeatmapCard: View {
    let history: PrayerHistoryMap
    let selectedDate: String
    let palette: ThemePalette
    let onSelectDate: (String) -> Void
    let onOpenRecapCard: () -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
    @State private var cachedSummary: IbadahAnalyticsSummary?

    var body: some View {
        let summary = cachedSummary ?? IbadahAnalytics.compute(history: history)
        let visibleCells = Array(summary.cells.suffix(35))

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.accent10)
                        Text("Peta Istiqomah & Streak")
                            .font(.system(size: 15.5, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                    }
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
                        Text("Rekap")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(palette.accentForeground)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(
                        Capsule()
                            .fill(palette.accent10)
                            .shadow(color: palette.accent10.opacity(0.28), radius: 8, y: 2)
                    )
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.94))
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
                    .frame(width: 0.6)
                    .padding(.vertical, 9)
                metricBox(
                    icon: "trophy.fill",
                    iconColor: palette.success,
                    title: "TERPANJANG",
                    value: "\(summary.longestStreak)",
                    unit: "hari"
                )
                Rectangle()
                    .fill(palette.separator)
                    .frame(width: 0.6)
                    .padding(.vertical, 9)
                metricBox(
                    icon: "sparkles",
                    iconColor: palette.accent10,
                    title: "WAJIB",
                    value: "\(summary.completionPct)%",
                    unit: "\(summary.perfectDays) full"
                )
            }
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(palette.base60.opacity(0.86))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(palette.borderSubtle, lineWidth: 0.9)
                    )
            )

            // Interactive 7-Column Heatmap Grid
            VStack(spacing: 10) {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(visibleCells) { cell in
                        let isSelected = cell.date == selectedDate
                        Button {
                            Haptics.selection()
                            withAnimation(LivingMotion.snap) {
                                onSelectDate(cell.date)
                            }
                        } label: {
                            ZStack(alignment: .topTrailing) {
                                Text("\(cell.dayNum)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(cellTextColor(for: cell.intensity))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 36)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(cellFillColor(for: cell.intensity))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .strokeBorder(
                                                        isSelected ? palette.accent10 : cellBorderColor(for: cell.intensity),
                                                        lineWidth: isSelected ? 2 : 0.85
                                                    )
                                            )
                                            .shadow(
                                                color: isSelected ? palette.accent10.opacity(0.35) : .clear,
                                                radius: 6,
                                                y: 1
                                            )
                                    )

                                if cell.isToday {
                                    Circle()
                                        .fill(palette.textPrimary)
                                        .frame(width: 5, height: 5)
                                        .padding(4)
                                }
                            }
                        }
                        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.90))
                    }
                }

                HStack(spacing: 6) {
                    Text("35 hari terakhir")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(palette.textMuted)
                    Spacer()
                    Text("0")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.textMuted)
                    ForEach(0..<5, id: \.self) { lvl in
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(cellFillColor(for: lvl))
                            .frame(width: 11, height: 11)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                    .strokeBorder(cellBorderColor(for: lvl), lineWidth: 0.6)
                            )
                    }
                    Text("5/5")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.success)
                }
            }
        }
        .padding(16)
        .noirGlassCard(palette: palette, cornerRadius: 26)
        .onAppear {
            if cachedSummary == nil {
                cachedSummary = IbadahAnalytics.compute(history: history)
            }
        }
        .onChange(of: history) { _, newHistory in
            cachedSummary = IbadahAnalytics.compute(history: newHistory)
        }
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
                    .monospacedDigit()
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

import SwiftUI

struct CelestialArcSnapshot: Sendable {
    struct Node: Identifiable, Sendable {
        let id: String
        let label: String
        let position: Double
        let passed: Bool
        let active: Bool
    }

    let progress: Double
    let phase: SkyPhase
    let nodes: [Node]

    static func compute(now: Date, times: DailyPrayerTimes, calendar: Calendar = .current) -> CelestialArcSnapshot {
        let comps = calendar.dateComponents([.hour, .minute, .second], from: now)
        let nowMin = Double((comps.hour ?? 0) * 60 + (comps.minute ?? 0)) + Double(comps.second ?? 0) / 60.0

        let subuh = parseMinutes(times.subuh, fallback: 270)
        let dhuha = parseMinutes(times.dhuha, fallback: 390)
        let dzuhur = parseMinutes(times.dzuhur, fallback: 715)
        let ashar = parseMinutes(times.ashar, fallback: 915)
        let maghrib = parseMinutes(times.maghrib, fallback: 1075)
        let isya = parseMinutes(times.isya, fallback: 1145)

        let phase: SkyPhase
        if nowMin >= subuh && nowMin < dhuha {
            phase = .subuh
        } else if nowMin >= dhuha && nowMin < dzuhur {
            phase = .dhuha
        } else if nowMin >= dzuhur && nowMin < ashar {
            phase = .dzuhur
        } else if nowMin >= ashar && nowMin < maghrib {
            phase = .ashar
        } else if nowMin >= maghrib && nowMin < isya {
            phase = .maghrib
        } else {
            phase = .isya
        }

        let positions: [Double] = [0.07, 0.285, 0.50, 0.715, 0.93]
        let raw: [(String, String, Double, Double)] = [
            ("SUBUH", "Subuh", subuh, positions[0]),
            ("DZUHUR", "Dzuhur", dzuhur, positions[1]),
            ("ASHAR", "Ashar", ashar, positions[2]),
            ("MAGHRIB", "Magrib", maghrib, positions[3]),
            ("ISYA", "Isya", isya, positions[4])
        ]

        var progress = 0.02
        if nowMin < raw[0].2 {
            progress = 0.02
        } else if nowMin >= raw[raw.count - 1].2 {
            let afterIsya = min(1.0, (nowMin - isya) / 180.0)
            progress = positions[4] + afterIsya * (1.0 - positions[4])
        } else {
            for idx in 0..<(raw.count - 1) {
                let a = raw[idx]
                let b = raw[idx + 1]
                if nowMin >= a.2 && nowMin <= b.2 {
                    let ratio = (nowMin - a.2) / max(1.0, b.2 - a.2)
                    progress = a.3 + ratio * (b.3 - a.3)
                    break
                }
            }
        }

        var activeIdx = -1
        for idx in stride(from: raw.count - 1, through: 0, by: -1) {
            if nowMin >= raw[idx].2 {
                activeIdx = idx
                break
            }
        }

        let nodes = raw.enumerated().map { idx, item in
            Node(
                id: item.0,
                label: item.1,
                position: item.3,
                passed: nowMin >= item.2,
                active: idx == activeIdx
            )
        }

        return CelestialArcSnapshot(progress: max(0.02, min(1.0, progress)), phase: phase, nodes: nodes)
    }

    private static func parseMinutes(_ hhmm: String, fallback: Double) -> Double {
        let parts = hhmm.split(separator: ":")
        guard parts.count == 2, let h = Double(parts[0]), let m = Double(parts[1]) else { return fallback }
        return h * 60.0 + m
    }
}

struct CelestialArcView: View {
    let snapshot: CelestialArcSnapshot

    private func pointOnArc(t: Double, width: CGFloat, baseY: CGFloat, peakY: CGFloat) -> CGPoint {
        let x0: CGFloat = 14
        let x1: CGFloat = width - 14
        let cx: CGFloat = width / 2
        let inv = 1.0 - t
        let x = CGFloat(inv * inv) * x0 + CGFloat(2.0 * inv * t) * cx + CGFloat(t * t) * x1
        let y = CGFloat(inv * inv) * baseY + CGFloat(2.0 * inv * t) * peakY + CGFloat(t * t) * baseY
        return CGPoint(x: x, y: y)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Lintasan Waktu · \(snapshot.phase.label)")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.8))
                Spacer()
                Text(snapshot.phase.subtitle)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.5))
            }

            GeometryReader { geo in
                let w = max(120, geo.size.width)
                let baseY: CGFloat = 46
                let peakY: CGFloat = 4
                let currentPt = pointOnArc(t: snapshot.progress, width: w, baseY: baseY, peakY: peakY)

                ZStack {
                    // Horizon line
                    Path { p in
                        p.move(to: CGPoint(x: 10, y: baseY))
                        p.addLine(to: CGPoint(x: w - 10, y: baseY))
                    }
                    .stroke(Color.white.opacity(0.10), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

                    // Base track arc
                    Path { p in
                        p.move(to: CGPoint(x: 14, y: baseY))
                        p.addQuadCurve(to: CGPoint(x: w - 14, y: baseY), control: CGPoint(x: w / 2, y: peakY))
                    }
                    .stroke(Color.white.opacity(0.20), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

                    // Elapsed progress arc
                    Path { p in
                        p.move(to: CGPoint(x: 14, y: baseY))
                        p.addQuadCurve(to: CGPoint(x: w - 14, y: baseY), control: CGPoint(x: w / 2, y: peakY))
                    }
                    .trim(from: 0, to: max(0.02, snapshot.progress))
                    .stroke(snapshot.phase.arcColor, style: StrokeStyle(lineWidth: 2.8, lineCap: .round))

                    // 5 Wajib Prayer Nodes
                    ForEach(snapshot.nodes) { node in
                        let pt = pointOnArc(t: node.position, width: w, baseY: baseY, peakY: peakY)
                        Circle()
                            .fill(node.passed ? snapshot.phase.arcColor : Color(hex: 0x0A1A1B))
                            .frame(width: node.active ? 9 : 6.5, height: node.active ? 9 : 6.5)
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.white.opacity(node.passed ? 0.92 : 0.35), lineWidth: node.active ? 1.6 : 1)
                            )
                            .position(pt)

                        Text(node.label)
                            .font(.system(size: 9, weight: node.active ? .bold : .medium))
                            .foregroundStyle(node.active ? Color.white : (node.passed ? Color.white.opacity(0.72) : Color.white.opacity(0.45)))
                            .position(x: pt.x, y: 60)
                    }

                    // Live Sun / Lunar Orb
                    Circle()
                        .fill(snapshot.phase.arcColor.opacity(0.26))
                        .frame(width: 20, height: 20)
                        .position(currentPt)

                    Circle()
                        .fill(snapshot.phase.arcColor)
                        .frame(width: 11, height: 11)
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.6))
                        .position(currentPt)
                }
            }
            .frame(height: 68)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.22))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                )
        )
    }
}

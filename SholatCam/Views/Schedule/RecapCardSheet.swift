import Photos
import SwiftUI
import UIKit

struct RecapCardSheet: View {
    let history: PrayerHistoryMap
    let studentName: String
    let palette: ThemePalette
    let onSaved: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Namespace private var aspectNamespace

    @State private var isStoryAspect = false
    @State private var renderedImage: UIImage?
    @State private var savedToPhotos = false
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            ZStack {
                NoirAmbientBackdrop(palette: palette)

                VStack(spacing: 16) {
                    // Custom Liquid Glass Aspect Switcher
                    HStack(spacing: 6) {
                        aspectPill(title: "1:1 Feed", icon: "square.fill", isStory: false)
                        aspectPill(title: "9:16 Story", icon: "rectangle.portrait.fill", isStory: true)
                    }
                    .padding(4)
                    .background(
                        Capsule()
                            .fill(palette.surface30.opacity(0.92))
                            .overlay(Capsule().strokeBorder(palette.borderSubtle, lineWidth: 0.9))
                    )
                    .padding(.horizontal, 16)

                    if let renderedImage {
                        Image(uiImage: renderedImage)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [palette.accent10.opacity(0.55), Color.white.opacity(0.14)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 1.2
                                    )
                            )
                            .shadow(color: Color.black.opacity(0.55), radius: 24, y: 12)
                            .padding(.horizontal, 16)
                            .frame(maxHeight: 430)
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    } else {
                        ProgressView()
                            .tint(palette.accent10)
                            .frame(height: 300)
                    }

                    HStack(spacing: 10) {
                        Button {
                            saveToPhotos()
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: savedToPhotos ? "checkmark.circle.fill" : "square.and.arrow.down")
                                    .font(.system(size: 14.5, weight: .bold))
                                    .symbolEffect(.bounce, value: savedToPhotos)
                                Text(savedToPhotos ? "Tersimpan di Galeri" : "Simpan ke Galeri")
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            }
                            .foregroundStyle(savedToPhotos ? palette.successForeground : palette.accentForeground)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(
                                RoundedRectangle(cornerRadius: 17, style: .continuous)
                                    .fill(savedToPhotos ? palette.success : palette.accent10)
                                    .shadow(color: (savedToPhotos ? palette.success : palette.accent10).opacity(0.32), radius: 12, y: 4)
                            )
                        }
                        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.97))

                        if let renderedImage {
                            ShareLink(
                                item: Image(uiImage: renderedImage),
                                preview: SharePreview("Rekap Istiqomah SholatCam", image: Image(uiImage: renderedImage))
                            ) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(palette.textPrimary)
                                    .frame(width: 54, height: 50)
                                    .noirGlassCard(palette: palette, cornerRadius: 17, elevated: true)
                            }
                            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.94))
                        }
                    }
                    .padding(.horizontal, 16)

                    Spacer(minLength: 8)
                }
                .padding(.top, 12)
            }
            .navigationTitle("Kartu Rekap Istiqomah")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                        .fontWeight(.bold)
                        .foregroundStyle(palette.accent10)
                }
            }
            .onAppear {
                renderCard()
            }
            .onChange(of: isStoryAspect) { _, _ in
                savedToPhotos = false
                withAnimation(LivingMotion.liquid) {
                    renderCard()
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func aspectPill(title: String, icon: String, isStory: Bool) -> some View {
        let active = isStoryAspect == isStory
        return Button {
            Haptics.selection()
            withAnimation(LivingMotion.liquid) {
                isStoryAspect = isStory
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
            }
            .foregroundStyle(active ? palette.accentForeground : palette.textSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background {
                if active {
                    Capsule()
                        .fill(palette.accent10)
                        .matchedGeometryEffect(id: "recap_aspect_pill", in: aspectNamespace)
                        .shadow(color: palette.accent10.opacity(0.32), radius: 8, y: 2)
                }
            }
        }
        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.96))
    }

    private func renderCard() {
        let summary = IbadahAnalytics.compute(history: history)
        let width: CGFloat = 1080
        let height: CGFloat = isStoryAspect ? 1920 : 1080
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)

        renderedImage = renderer.image { ctx in
            let cg = ctx.cgContext

            // Camera Noir Gold OLED obsidian background
            let colors = [
                UIColor(red: 0.04, green: 0.04, blue: 0.055, alpha: 1).cgColor,
                UIColor(red: 0.015, green: 0.015, blue: 0.022, alpha: 1).cgColor,
                UIColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 1).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.55, 1]) {
                cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: width, y: height), options: [])
            }

            // Subtle top-right Solar Gold studio radial glow
            let glowColors = [
                UIColor(red: 0.980, green: 0.800, blue: 0.082, alpha: 0.20).cgColor,
                UIColor(red: 0.980, green: 0.800, blue: 0.082, alpha: 0.0).cgColor
            ] as CFArray
            if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0, 1]) {
                cg.drawRadialGradient(
                    glow,
                    startCenter: CGPoint(x: width * 0.82, y: height * 0.14),
                    startRadius: 20,
                    endCenter: CGPoint(x: width * 0.82, y: height * 0.14),
                    endRadius: width * 0.62,
                    options: []
                )
            }

            let padX: CGFloat = 84
            let topY: CGFloat = isStoryAspect ? 210 : 86

            let goldColor = UIColor(red: 0.980, green: 0.800, blue: 0.082, alpha: 1) // #FACC15 Solar Gold
            let greenColor = UIColor(red: 0.204, green: 0.827, blue: 0.600, alpha: 1) // #34D399 Emerald
            let whiteColor = UIColor(red: 0.961, green: 0.961, blue: 0.969, alpha: 1)
            let mutedColor = UIColor(red: 0.620, green: 0.627, blue: 0.667, alpha: 1)

            // Brand badge pill
            let pillRect = CGRect(x: padX, y: topY, width: 410, height: 54)
            let pillPath = UIBezierPath(roundedRect: pillRect, cornerRadius: 27)
            goldColor.withAlphaComponent(0.14).setFill()
            pillPath.fill()
            goldColor.withAlphaComponent(0.45).setStroke()
            pillPath.lineWidth = 2
            pillPath.stroke()

            ("SHOLATCAM · REKAP IBADAH" as NSString).draw(
                at: CGPoint(x: padX + 26, y: topY + 13),
                withAttributes: [.font: UIFont.systemFont(ofSize: 23, weight: .bold), .foregroundColor: goldColor]
            )

            ("Jurnal Istiqomah" as NSString).draw(
                at: CGPoint(x: padX, y: topY + 86),
                withAttributes: [.font: UIFont.systemFont(ofSize: 68, weight: .bold), .foregroundColor: whiteColor]
            )

            let dateFmt = DateFormatter()
            dateFmt.locale = Locale(identifier: "id_ID")
            dateFmt.dateFormat = "d MMMM yyyy"
            let cleanName = studentName.trimmingCharacters(in: .whitespacesAndNewlines)
            let subtitleText = cleanName.isEmpty
                ? "6 Nov 2026 – \(dateFmt.string(from: Date()))"
                : "\(cleanName) · s/d \(dateFmt.string(from: Date()))"
            (subtitleText as NSString).draw(
                at: CGPoint(x: padX, y: topY + 170),
                withAttributes: [.font: UIFont.systemFont(ofSize: 28, weight: .medium), .foregroundColor: mutedColor]
            )

            // 3 Metric Cards
            let statsY = topY + 242
            let gap: CGFloat = 24
            let cardW = (width - padX * 2 - gap * 2) / 3
            let cardH: CGFloat = 176
            let stats: [(String, String, UIColor)] = [
                ("STREAK AKTIF", "\(summary.currentStreak) hari", goldColor),
                ("KELENGKAPAN", "\(summary.completionPct)%", greenColor),
                ("HARI SEMPURNA", "\(summary.perfectDays) hari", whiteColor)
            ]

            for (idx, st) in stats.enumerated() {
                let cx = padX + CGFloat(idx) * (cardW + gap)
                let cRect = CGRect(x: cx, y: statsY, width: cardW, height: cardH)
                let cPath = UIBezierPath(roundedRect: cRect, cornerRadius: 28)
                UIColor(red: 0.09, green: 0.09, blue: 0.11, alpha: 0.94).setFill()
                cPath.fill()
                UIColor.white.withAlphaComponent(0.14).setStroke()
                cPath.lineWidth = 2
                cPath.stroke()

                (st.0 as NSString).draw(
                    at: CGPoint(x: cx + 26, y: statsY + 32),
                    withAttributes: [.font: UIFont.systemFont(ofSize: 19, weight: .bold), .foregroundColor: mutedColor]
                )
                (st.1 as NSString).draw(
                    at: CGPoint(x: cx + 26, y: statsY + 84),
                    withAttributes: [.font: UIFont.systemFont(ofSize: 46, weight: .bold), .foregroundColor: st.2]
                )
            }

            // Heatmap Panel — dynamically bounded so it never touches the footer signature
            let footerY = height - (isStoryAspect ? 114 : 52)
            let mapY = statsY + cardH + (isStoryAspect ? 56 : 30)
            let cells = Array(summary.cells.suffix(isStoryAspect ? 35 : 28))
            let cols = 7
            let rows = max(1, Int(ceil(Double(cells.count) / Double(cols))))
            let cellGap: CGFloat = isStoryAspect ? 16 : 12
            let panelPad: CGFloat = isStoryAspect ? 34 : 28
            let headerH: CGFloat = 46
            let panelW = width - padX * 2
            let maxPanelH = max(200, footerY - 36 - mapY)
            let rawCellW = floor((panelW - panelPad * 2 - cellGap * CGFloat(cols - 1)) / CGFloat(cols))
            let rawCellH = floor((maxPanelH - panelPad * 2 - headerH - cellGap * CGFloat(rows - 1)) / CGFloat(rows))
            let cellSize = max(36, min(rawCellW, rawCellH, isStoryAspect ? 106 : 64))
            let gridW = CGFloat(cols) * cellSize + CGFloat(cols - 1) * cellGap
            let gridStartX = padX + (panelW - gridW) / 2
            let panelH = panelPad * 2 + headerH + CGFloat(rows) * cellSize + CGFloat(rows - 1) * cellGap

            let pRect = CGRect(x: padX, y: mapY, width: panelW, height: panelH)
            let pPath = UIBezierPath(roundedRect: pRect, cornerRadius: 30)
            UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 0.94).setFill()
            pPath.fill()
            goldColor.withAlphaComponent(0.28).setStroke()
            pPath.lineWidth = 2
            pPath.stroke()

            let mapHeader = "PETA SHOLAT WAJIB (\(summary.totalWajibDone)/\(summary.totalWajibPossible) TERCATAT)"
            (mapHeader as NSString).draw(
                at: CGPoint(x: padX + panelPad, y: mapY + panelPad),
                withAttributes: [.font: UIFont.systemFont(ofSize: 22, weight: .bold), .foregroundColor: whiteColor]
            )

            let fills: [UIColor] = [
                UIColor.white.withAlphaComponent(0.06),
                goldColor.withAlphaComponent(0.24),
                goldColor.withAlphaComponent(0.48),
                goldColor.withAlphaComponent(0.78),
                greenColor
            ]

            for (idx, cell) in cells.enumerated() {
                let col = idx % cols
                let row = idx / cols
                let x = gridStartX + CGFloat(col) * (cellSize + cellGap)
                let y = mapY + panelPad + headerH + CGFloat(row) * (cellSize + cellGap)
                let cRect = CGRect(x: x, y: y, width: cellSize, height: cellSize)
                let cPath = UIBezierPath(roundedRect: cRect, cornerRadius: 14)
                fills[max(0, min(4, cell.intensity))].setFill()
                cPath.fill()

                let dayText = "\(cell.dayNum)" as NSString
                let font = UIFont.monospacedSystemFont(ofSize: cellSize * 0.34, weight: .bold)
                let textColor = cell.intensity >= 3 ? UIColor.black : whiteColor.withAlphaComponent(0.84)
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor]
                let tSize = dayText.size(withAttributes: attrs)
                dayText.draw(
                    at: CGPoint(x: x + (cellSize - tSize.width) / 2, y: y + (cellSize - tSize.height) / 2),
                    withAttributes: attrs
                )
            }

            ("sholat.naan.my.id · SholatCam Noir Gold" as NSString).draw(
                at: CGPoint(x: padX, y: footerY),
                withAttributes: [.font: UIFont.monospacedSystemFont(ofSize: 23, weight: .semibold), .foregroundColor: mutedColor]
            )
        }
    }

    private func saveToPhotos() {
        guard !isSaving, let image = renderedImage, let pngData = image.pngData() else { return }
        isSaving = true
        Task {
            defer { isSaving = false }
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else {
                Haptics.error()
                onSaved("Izin Galeri iPhone belum diberikan.")
                return
            }
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    let req = PHAssetCreationRequest.forAsset()
                    req.addResource(with: .photo, data: pngData, options: nil)
                }
                withAnimation(LivingMotion.bouncy) {
                    savedToPhotos = true
                }
                Haptics.success()
                onSaved("Kartu rekap HD berhasil disimpan ke Galeri iPhone!")
            } catch {
                Haptics.error()
                onSaved("Gagal menyimpan kartu rekap.")
            }
        }
    }
}

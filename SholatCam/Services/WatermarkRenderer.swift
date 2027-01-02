import CoreGraphics
import Foundation
import UIKit

// MARK: - Lightweight Decoded UIImage Cache (Prevents Main-Thread JPEG Re-Decoding During Scroll)

enum ImageDecodeCache {
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 48
        c.totalCostLimit = 32 * 1024 * 1024
        return c
    }()

    static func image(for id: UUID, data: Data) -> UIImage? {
        let key = id.uuidString as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let decoded = UIImage(data: data) else { return nil }
        let cost = Int(decoded.size.width * decoded.size.height * decoded.scale * decoded.scale * 4)
        cache.setObject(decoded, forKey: key, cost: max(1, cost))
        return decoded
    }
}

// MARK: - 100% Web-Parity GPS Map Camera Watermark & JPEG Compressor

enum WatermarkRenderer {
    /// Matches Web imageCompressor.ts (250 * 1024 = 256,000 bytes)
    static let maxJPEGBytes = 250 * 1024

    static func render(
        sourceImage: UIImage,
        location: LocationInfo?,
        capturedAt: Date,
        note: String,
        aspectRatio: AspectRatioOption = .square,
        applyWatermark: Bool = true
    ) async -> Data {
        // Match Web behavior:
        // - applyWatermark == true: center-crop to selected aspectRatio, cap longest edge at 1080px
        // - applyWatermark == false: preserve natural aspect ratio (just like Web GalleryPicker), cap longest edge at 1080px
        let prepared = prepareNormalized(
            sourceImage,
            aspectRatio: applyWatermark ? aspectRatio : nil,
            maxEdge: 1080
        )

        let finalImage: UIImage
        if applyWatermark {
            let tiles = await fetchSatelliteTileNeighborhood(location: location)
            finalImage = drawGPSMapWatermark(
                on: prepared,
                tiles: tiles,
                location: location,
                capturedAt: capturedAt,
                note: note
            )
        } else {
            finalImage = prepared
        }

        return compressToMaxBytes(finalImage, maxBytes: maxJPEGBytes)
    }

    /// Exact parity with Web `compressCanvasToMaxBytes` in `imageCompressor.ts`
    static func compressToMaxBytes(_ image: UIImage, maxBytes: Int = maxJPEGBytes) -> Data {
        var quality: CGFloat = 0.82
        var current = image
        var data = current.jpegData(compressionQuality: quality) ?? Data()

        // Step 1: reduce JPEG quality from 0.82 down to > 0.45 in 0.08 steps
        while data.count > maxBytes && quality > 0.45 {
            quality -= 0.08
            data = current.jpegData(compressionQuality: quality) ?? data
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        // Step 2: if still above limit, downscale resolution by 0.82x while width > 640
        while data.count > maxBytes && current.size.width > 640 {
            let newSize = CGSize(
                width: max(1, round(current.size.width * 0.82)),
                height: max(1, round(current.size.height * 0.82))
            )
            let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
            current = renderer.image { _ in
                current.draw(in: CGRect(origin: .zero, size: newSize))
            }
            data = current.jpegData(compressionQuality: max(0.55, quality)) ?? data
        }

        return data
    }

    private static func prepareNormalized(
        _ image: UIImage,
        aspectRatio: AspectRatioOption?,
        maxEdge: CGFloat
    ) -> UIImage {
        let srcW = image.size.width
        let srcH = image.size.height
        guard srcW > 0, srcH > 0 else { return image }

        let croppedW: CGFloat
        let croppedH: CGFloat
        if let aspectRatio {
            let targetRatio = aspectRatio.numericRatio
            let srcRatio = srcW / srcH
            if srcRatio > targetRatio {
                croppedH = srcH
                croppedW = srcH * targetRatio
            } else {
                croppedW = srcW
                croppedH = srcW / targetRatio
            }
        } else {
            croppedW = srcW
            croppedH = srcH
        }

        let longest = max(croppedW, croppedH)
        let scaleDown = longest > maxEdge ? (maxEdge / longest) : 1.0
        let outSize = CGSize(
            width: max(1, round(croppedW * scaleDown)),
            height: max(1, round(croppedH * scaleDown))
        )

        let drawW = srcW * scaleDown
        let drawH = srcH * scaleDown
        let drawOrigin = CGPoint(
            x: (outSize.width - drawW) / 2.0,
            y: (outSize.height - drawH) / 2.0
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: outSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: drawOrigin, size: CGSize(width: drawW, height: drawH)))
        }
    }

    // MARK: - 2x2 Satellite Tile Neighborhood (Exact Web Parity)

    private struct SatelliteNeighborhood {
        let dxStart: Int
        let dyStart: Int
        let centerInGridX: Double
        let centerInGridY: Double
        /// 4 tiles in order: (0,0), (1,0), (0,1), (1,1) relative to (dxStart, dyStart)
        let images: [UIImage?]
    }

    private static func fetchSatelliteTileNeighborhood(location: LocationInfo?) async -> SatelliteNeighborhood? {
        guard let location else { return nil }
        let tile = LocationService.latLngToTile(
            latitude: location.latitude,
            longitude: location.longitude,
            zoom: 16
        )
        let dxStart = tile.offsetX < 0.5 ? -1 : 0
        let dyStart = tile.offsetY < 0.5 ? -1 : 0
        let centerInGridX = tile.offsetX - Double(dxStart)
        let centerInGridY = tile.offsetY - Double(dyStart)

        let offsets: [(Int, Int)] = [
            (dxStart, dyStart),
            (dxStart + 1, dyStart),
            (dxStart, dyStart + 1),
            (dxStart + 1, dyStart + 1)
        ]

        var results = Array<UIImage?>(repeating: nil, count: 4)
        await withTaskGroup(of: (Int, UIImage?).self) { group in
            for (idx, offset) in offsets.enumerated() {
                let tx = tile.x + offset.0
                let ty = tile.y + offset.1
                let urlStr = "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/\(tile.zoom)/\(ty)/\(tx)"
                group.addTask {
                    guard let url = URL(string: urlStr) else { return (idx, nil) }
                    var req = URLRequest(url: url)
                    req.timeoutInterval = 2.5
                    do {
                        let (data, response) = try await URLSession.shared.data(for: req)
                        guard let http = response as? HTTPURLResponse,
                              (200...299).contains(http.statusCode),
                              let img = UIImage(data: data) else {
                            return (idx, nil)
                        }
                        return (idx, img)
                    } catch {
                        return (idx, nil)
                    }
                }
            }
            for await (idx, img) in group {
                results[idx] = img
            }
        }

        guard results.contains(where: { $0 != nil }) else { return nil }
        return SatelliteNeighborhood(
            dxStart: dxStart,
            dyStart: dyStart,
            centerInGridX: centerInGridX,
            centerInGridY: centerInGridY,
            images: results
        )
    }

    // MARK: - CoreGraphics 1:1 Web Watermark Renderer

    private static func drawGPSMapWatermark(
        on image: UIImage,
        tiles: SatelliteNeighborhood?,
        location: LocationInfo?,
        capturedAt: Date,
        note: String
    ) -> UIImage {
        let width = image.size.width
        let height = image.size.height

        let pad = round(width * 0.024)
        let glassW = width - pad * 2
        let cardHeight = round(glassW * 0.305)
        let mapH = cardHeight
        let mapW = round(glassW * 0.245)
        let bottomY = height - pad - cardHeight
        let gap = round(pad * 0.6)
        let cardRadius = round(pad * 0.72)

        let glassX = pad + mapW + gap
        let rightCardW = glassW - mapW - gap
        let badgeH = round(cardHeight * 0.19)
        let badgeW = round(rightCardW * 0.42)
        let badgeX = glassX + rightCardW - badgeW
        let badgeY = bottomY - badgeH
        let r = cardRadius
        let br = round(badgeH * 0.34)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        return renderer.image { rendererCtx in
            let ctx = rendererCtx.cgContext

            // 1. Base photo
            image.draw(in: CGRect(x: 0, y: 0, width: width, height: height))

            // 2. Unified folder-tab dark translucent card + badge ("GPS Map Camera")
            ctx.saveGState()
            let cardPath = CGMutablePath()
            cardPath.move(to: CGPoint(x: glassX + r, y: bottomY))
            cardPath.addLine(to: CGPoint(x: badgeX - br * 0.6, y: bottomY))
            cardPath.addQuadCurve(
                to: CGPoint(x: badgeX, y: bottomY - br * 0.6),
                control: CGPoint(x: badgeX, y: bottomY)
            )
            cardPath.addLine(to: CGPoint(x: badgeX, y: badgeY + br))
            cardPath.addArc(
                tangent1End: CGPoint(x: badgeX, y: badgeY),
                tangent2End: CGPoint(x: badgeX + br, y: badgeY),
                radius: br
            )
            cardPath.addLine(to: CGPoint(x: badgeX + badgeW - br, y: badgeY))
            cardPath.addArc(
                tangent1End: CGPoint(x: badgeX + badgeW, y: badgeY),
                tangent2End: CGPoint(x: badgeX + badgeW, y: badgeY + br),
                radius: br
            )
            cardPath.addLine(to: CGPoint(x: glassX + rightCardW, y: bottomY + cardHeight - r))
            cardPath.addArc(
                tangent1End: CGPoint(x: glassX + rightCardW, y: bottomY + cardHeight),
                tangent2End: CGPoint(x: glassX + rightCardW - r, y: bottomY + cardHeight),
                radius: r
            )
            cardPath.addLine(to: CGPoint(x: glassX + r, y: bottomY + cardHeight))
            cardPath.addArc(
                tangent1End: CGPoint(x: glassX, y: bottomY + cardHeight),
                tangent2End: CGPoint(x: glassX, y: bottomY + cardHeight - r),
                radius: r
            )
            cardPath.addLine(to: CGPoint(x: glassX, y: bottomY + r))
            cardPath.addArc(
                tangent1End: CGPoint(x: glassX, y: bottomY),
                tangent2End: CGPoint(x: glassX + r, y: bottomY),
                radius: r
            )
            cardPath.closeSubpath()
            ctx.setFillColor(UIColor(red: 28/255, green: 22/255, blue: 18/255, alpha: 0.78).cgColor)
            ctx.addPath(cardPath)
            ctx.fillPath()

            // 3. Colorful GPS Map Camera mini-icon inside badge
            let iconS = round(badgeH * 0.68)
            let iconX = badgeX + round(badgeH * 0.28)
            let iconY = badgeY + round((badgeH - iconS) / 2)
            ctx.saveGState()
            let iconRect = CGRect(x: iconX, y: iconY, width: iconS, height: iconS)
            let iconClip = UIBezierPath(roundedRect: iconRect, cornerRadius: round(iconS * 0.22)).cgPath
            ctx.addPath(iconClip)
            ctx.clip()

            // Sky/water blue (#38BDF8)
            ctx.setFillColor(UIColor(red: 56/255, green: 189/255, blue: 248/255, alpha: 1).cgColor)
            ctx.fill(iconRect)
            // Green land (#22C55E)
            ctx.setFillColor(UIColor(red: 34/255, green: 197/255, blue: 94/255, alpha: 1).cgColor)
            ctx.fill(CGRect(x: iconX, y: iconY + iconS * 0.45, width: iconS * 0.65, height: iconS * 0.55))
            // Yellow road/accent (#FACC15)
            ctx.setFillColor(UIColor(red: 250/255, green: 204/255, blue: 21/255, alpha: 1).cgColor)
            ctx.fill(CGRect(x: iconX + iconS * 0.58, y: iconY + iconS * 0.55, width: iconS * 0.42, height: iconS * 0.45))

            let lcx = iconX + iconS / 2
            let lcy = iconY + iconS / 2
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: lcx - iconS * 0.34, y: lcy - iconS * 0.34, width: iconS * 0.68, height: iconS * 0.68))
            ctx.setFillColor(UIColor(red: 15/255, green: 23/255, blue: 42/255, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: lcx - iconS * 0.24, y: lcy - iconS * 0.24, width: iconS * 0.48, height: iconS * 0.48))
            ctx.setFillColor(UIColor(red: 56/255, green: 189/255, blue: 248/255, alpha: 1).cgColor)
            let glintR = iconS * 0.07
            ctx.fillEllipse(in: CGRect(x: lcx - iconS * 0.06 - glintR, y: lcy - iconS * 0.06 - glintR, width: glintR * 2, height: glintR * 2))
            ctx.restoreGState()

            // Badge title text ("GPS Map Camera")
            let badgeFontSize = max(10, round(badgeH * 0.48))
            let badgeFont = UIFont.systemFont(ofSize: badgeFontSize, weight: .semibold)
            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: badgeFont,
                .foregroundColor: UIColor.white
            ]
            let badgeText = "GPS Map Camera" as NSString
            let badgeTextSize = badgeText.size(withAttributes: badgeAttrs)
            badgeText.draw(
                at: CGPoint(
                    x: iconX + iconS + round(badgeH * 0.25),
                    y: badgeY + (badgeH - badgeTextSize.height) / 2
                ),
                withAttributes: badgeAttrs
            )
            ctx.restoreGState()

            // 4. Separate 3:4 satellite map (bottom-left), dead-centered on exact GPS coordinate
            let mapX = pad
            let mapY = bottomY
            let mapRect = CGRect(x: mapX, y: mapY, width: mapW, height: mapH)
            ctx.saveGState()
            let mapClip = UIBezierPath(roundedRect: mapRect, cornerRadius: min(cardRadius, min(mapW / 2, mapH / 2))).cgPath
            ctx.addPath(mapClip)
            ctx.clip()

            if let tiles {
                let tileDrawSize = mapH
                let originX = mapX + mapW / 2 - CGFloat(tiles.centerInGridX) * tileDrawSize
                let originY = mapY + mapH / 2 - CGFloat(tiles.centerInGridY) * tileDrawSize
                let gridPositions: [(Int, Int)] = [(0, 0), (1, 0), (0, 1), (1, 1)]
                for (idx, pos) in gridPositions.enumerated() {
                    guard let tileImg = tiles.images[idx] else { continue }
                    let rect = CGRect(
                        x: originX + CGFloat(pos.0) * tileDrawSize,
                        y: originY + CGFloat(pos.1) * tileDrawSize,
                        width: tileDrawSize,
                        height: tileDrawSize
                    )
                    tileImg.draw(in: rect)
                }
            } else {
                // Offline dark grid fallback matching Web (#141A26 + 4x4 grid)
                ctx.setFillColor(UIColor(red: 20/255, green: 26/255, blue: 38/255, alpha: 1).cgColor)
                ctx.fill(mapRect)
                ctx.setStrokeColor(UIColor(white: 1.0, alpha: 0.14).cgColor)
                ctx.setLineWidth(1)
                let step = mapW / 4
                for i in 1..<4 {
                    let fi = CGFloat(i)
                    ctx.move(to: CGPoint(x: mapX + fi * step, y: mapY))
                    ctx.addLine(to: CGPoint(x: mapX + fi * step, y: mapY + mapH))
                    ctx.move(to: CGPoint(x: mapX, y: mapY + fi * step))
                    ctx.addLine(to: CGPoint(x: mapX + mapW, y: mapY + fi * step))
                }
                ctx.strokePath()
            }

            drawPinMarker(
                in: ctx,
                cx: mapX + mapW / 2,
                cy: mapY + mapH / 2,
                size: round(mapW * 0.28)
            )
            ctx.restoreGState()

            // 5. Metadata text inside dark translucent card (right)
            let infoX = glassX + round(pad * 0.65)
            let infoW = rightCardW - round(pad * 1.3)

            let titleSize = max(13, round(cardHeight * 0.132))
            let bodySize = max(9, round(cardHeight * 0.088))

            let rawRegion = location?.regionTitle.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let baseRegion = rawRegion.isEmpty ? "Lokasi Perangkat, Indonesia" : rawRegion
            let regionDisplay = baseRegion.contains("🇮🇩") ? baseRegion : "\(baseRegion) 🇮🇩"

            let rawAddr = location?.fullAddress.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let addressText = rawAddr.isEmpty ? "Koordinat GPS belum tersedia" : rawAddr

            let coordsText = location.map {
                String(format: "Lat %.6f, Long %.6f", $0.latitude, $0.longitude)
            } ?? "Lat -, Long -"

            let timeText = PrayerDetector.formatWatermarkTimestamp(capturedAt)

            let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
            let safeNote = (trimmedNote.isEmpty || trimmedNote == "Captured by GPS Map Hanan")
                ? "Captured by GPS Map Camera"
                : trimmedNote
            let noteText = "Note : \(safeNote)"

            let textShadow = NSShadow()
            textShadow.shadowColor = UIColor(white: 0, alpha: 0.72)
            textShadow.shadowBlurRadius = 5
            textShadow.shadowOffset = CGSize(width: 0, height: 1)

            let titleFont = UIFont.systemFont(ofSize: titleSize, weight: .bold)
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: titleFont,
                .foregroundColor: UIColor.white,
                .shadow: textShadow
            ]

            let bodyFont = UIFont.systemFont(ofSize: bodySize, weight: .medium)
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: bodyFont,
                .foregroundColor: UIColor(white: 1.0, alpha: 0.96),
                .shadow: textShadow
            ]

            let noteAttrs: [NSAttributedString.Key: Any] = [
                .font: bodyFont,
                .foregroundColor: UIColor(white: 1.0, alpha: 0.90),
                .shadow: textShadow
            ]

            var cursorY = bottomY + round(cardHeight * 0.075)

            let titleLines = wrapTextLines(regionDisplay, attributes: titleAttrs, maxWidth: infoW, maxLines: 2)
            for line in titleLines {
                (line as NSString).draw(at: CGPoint(x: infoX, y: cursorY), withAttributes: titleAttrs)
                cursorY += titleSize * 1.14
            }

            cursorY += bodySize * 0.2

            let addrLines = wrapTextLines(addressText, attributes: bodyAttrs, maxWidth: infoW, maxLines: 2)
            for line in addrLines {
                (line as NSString).draw(at: CGPoint(x: infoX, y: cursorY), withAttributes: bodyAttrs)
                cursorY += bodySize * 1.18
            }

            (coordsText as NSString).draw(at: CGPoint(x: infoX, y: cursorY), withAttributes: bodyAttrs)
            cursorY += bodySize * 1.2

            (timeText as NSString).draw(at: CGPoint(x: infoX, y: cursorY), withAttributes: bodyAttrs)
            cursorY += bodySize * 1.2

            (noteText as NSString).draw(at: CGPoint(x: infoX, y: cursorY), withAttributes: noteAttrs)
        }
    }

    /// Exact parity with Web `drawPinMarker` in `watermarkRenderer.ts`
    private static func drawPinMarker(in ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat) {
        ctx.saveGState()
        let headY = cy - size * 0.68
        let radius = size * 0.34

        let pinPath = CGMutablePath()
        pinPath.addArc(
            center: CGPoint(x: cx, y: headY),
            radius: radius,
            startAngle: .pi,
            endAngle: 0,
            clockwise: false
        )
        pinPath.addCurve(
            to: CGPoint(x: cx, y: cy),
            control1: CGPoint(x: cx + radius, y: cy - size * 0.41),
            control2: CGPoint(x: cx, y: cy)
        )
        pinPath.addCurve(
            to: CGPoint(x: cx - radius, y: headY),
            control1: CGPoint(x: cx, y: cy),
            control2: CGPoint(x: cx - radius, y: cy - size * 0.41)
        )
        pinPath.closeSubpath()

        ctx.setFillColor(UIColor(red: 239/255, green: 68/255, blue: 68/255, alpha: 1).cgColor) // #EF4444
        ctx.setStrokeColor(UIColor.white.cgColor)
        ctx.setLineWidth(max(1.5, size * 0.12))
        ctx.addPath(pinPath)
        ctx.drawPath(using: .fillStroke)

        // Dark crimson inner dot (#7F1D1D)
        let dotR = size * 0.12
        ctx.setFillColor(UIColor(red: 127/255, green: 29/255, blue: 29/255, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: cx - dotR, y: headY - dotR, width: dotR * 2, height: dotR * 2))
        ctx.restoreGState()
    }

    /// Exact parity with Web `wrapTextLines` in `watermarkRenderer.ts`
    private static func wrapTextLines(
        _ text: String,
        attributes: [NSAttributedString.Key: Any],
        maxWidth: CGFloat,
        maxLines: Int
    ) -> [String] {
        let words = text.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        var lines: [String] = []
        var current = ""

        for word in words {
            let test = current.isEmpty ? word : "\(current) \(word)"
            if (test as NSString).size(withAttributes: attributes).width <= maxWidth {
                current = test
            } else {
                if !current.isEmpty { lines.append(current) }
                current = word
                if lines.count == maxLines { break }
            }
        }
        if !current.isEmpty && lines.count < maxLines {
            lines.append(current)
        }
        if lines.count == maxLines {
            var last = lines[maxLines - 1]
            while (last as NSString).size(withAttributes: attributes).width > maxWidth && last.count > 4 {
                last = String(last.dropLast(4)) + "..."
                if (last as NSString).size(withAttributes: attributes).width <= maxWidth { break }
                last = String(last.dropLast(3))
            }
            lines[maxLines - 1] = last
        }
        return lines
    }
}

import CoreGraphics
import Foundation
import UIKit

enum WatermarkRenderer {
    static let maxJPEGBytes = 350_000

    static func render(
        sourceImage: UIImage,
        location: LocationInfo?,
        capturedAt: Date,
        note: String,
        aspectRatio: AspectRatioOption = .square,
        applyWatermark: Bool = true
    ) async -> Data {
        // Downsample first (scale = 1.0) so 12MP-48MP iPhone photos never OOM during orientation normalization
        let prepared = prepareNormalizedAndCropped(sourceImage, aspectRatio: aspectRatio, maxEdge: 1200)

        let finalImage: UIImage
        if applyWatermark {
            let mapSnapshot = await fetchSatelliteMiniMap(location: location, size: 220)
            finalImage = drawGPSMapWatermark(
                on: prepared,
                mapImage: mapSnapshot,
                location: location,
                capturedAt: capturedAt,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? "Captured by GPS Map Camera"
                    : note
            )
        } else {
            finalImage = prepared
        }

        return compressToMaxBytes(finalImage, maxBytes: maxJPEGBytes)
    }

    static func compressToMaxBytes(_ image: UIImage, maxBytes: Int = maxJPEGBytes) -> Data {
        var quality: CGFloat = 0.88
        var current = image
        var data = current.jpegData(compressionQuality: quality) ?? Data()

        while data.count > maxBytes && quality > 0.42 {
            quality -= 0.08
            data = current.jpegData(compressionQuality: quality) ?? data
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        while data.count > maxBytes && max(current.size.width, current.size.height) > 720 {
            let newSize = CGSize(
                width: round(current.size.width * 0.85),
                height: round(current.size.height * 0.85)
            )
            let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
            current = renderer.image { _ in
                current.draw(in: CGRect(origin: .zero, size: newSize))
            }
            data = current.jpegData(compressionQuality: max(0.55, quality)) ?? data
        }

        return data
    }

    private static func prepareNormalizedAndCropped(
        _ image: UIImage,
        aspectRatio: AspectRatioOption,
        maxEdge: CGFloat
    ) -> UIImage {
        let srcW = image.size.width
        let srcH = image.size.height
        guard srcW > 0, srcH > 0 else { return image }

        let targetRatio = aspectRatio.numericRatio
        let srcRatio = srcW / srcH

        let croppedW: CGFloat
        let croppedH: CGFloat
        if srcRatio > targetRatio {
            croppedH = srcH
            croppedW = srcH * targetRatio
        } else {
            croppedW = srcW
            croppedH = srcW / targetRatio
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

    private static func fetchSatelliteMiniMap(location: LocationInfo?, size: CGFloat) async -> UIImage? {
        guard let location else { return nil }
        let tile = LocationService.latLngToTile(
            latitude: location.latitude,
            longitude: location.longitude,
            zoom: 16
        )
        guard let url = tile.tileURL else { return nil }

        var req = URLRequest(url: url)
        req.timeoutInterval = 3.0
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let tileImg = UIImage(data: data) else {
                return nil
            }
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1.0
            format.opaque = true
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
            return renderer.image { _ in
                let scale: CGFloat = 1.6
                let drawSize = size * scale
                let dx = (0.5 - tile.offsetX) * size * 0.62
                let dy = (0.5 - tile.offsetY) * size * 0.62
                let origin = CGPoint(
                    x: (size - drawSize) / 2.0 + dx,
                    y: (size - drawSize) / 2.0 + dy
                )
                tileImg.draw(in: CGRect(origin: origin, size: CGSize(width: drawSize, height: drawSize)))
            }
        } catch {
            return nil
        }
    }

    private static func drawGPSMapWatermark(
        on image: UIImage,
        mapImage: UIImage?,
        location: LocationInfo?,
        capturedAt: Date,
        note: String
    ) -> UIImage {
        let size = image.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            image.draw(in: CGRect(origin: .zero, size: size))

            let pad = round(size.width * 0.025)
            // Keep card height bounded relative to width so 9:16 watermark text never clips/truncates
            let cardW = size.width - pad * 2
            let cardH = round(cardW * 0.305)
            let mapH = cardH
            let mapW = round(cardW * 0.245)
            let gap = round(pad * 0.6)
            let cardX = pad + mapW + gap
            let rightCardW = cardW - mapW - gap
            let cardY = size.height - pad - cardH
            let cardRadius = round(pad * 0.72)

            // 1. Unified folder-tab dark translucent card + badge ("GPS Map Camera")
            let badgeFontSize = max(10, round(cardH * 0.095))
            let badgeFont = UIFont.systemFont(ofSize: badgeFontSize, weight: .semibold)
            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: badgeFont,
                .foregroundColor: UIColor.white
            ]
            let badgeText = "GPS Map Camera"
            let badgeTextSize = (badgeText as NSString).size(withAttributes: badgeAttrs)
            let lensSize = round(badgeTextSize.height * 1.15)
            let badgeH = badgeTextSize.height + pad * 0.55
            let badgeW = lensSize + pad * 0.5 + badgeTextSize.width + pad * 1.2
            let badgeRect = CGRect(
                x: cardX + rightCardW - badgeW,
                y: cardY - badgeH,
                width: badgeW,
                height: badgeH
            )
            let darkBg = UIColor(red: 28/255, green: 22/255, blue: 18/255, alpha: 0.78)
            let unifiedPath = UIBezierPath()
            let br = round(badgeH * 0.34)
            unifiedPath.move(to: CGPoint(x: cardX + cardRadius, y: cardY))
            unifiedPath.addLine(to: CGPoint(x: badgeRect.minX, y: cardY))
            unifiedPath.addLine(to: CGPoint(x: badgeRect.minX, y: badgeRect.minY + br))
            unifiedPath.addArc(withCenter: CGPoint(x: badgeRect.minX + br, y: badgeRect.minY + br), radius: br, startAngle: .pi, endAngle: .pi * 1.5, clockwise: true)
            unifiedPath.addLine(to: CGPoint(x: badgeRect.maxX - br, y: badgeRect.minY))
            unifiedPath.addArc(withCenter: CGPoint(x: badgeRect.maxX - br, y: badgeRect.minY + br), radius: br, startAngle: .pi * 1.5, endAngle: 0, clockwise: true)
            unifiedPath.addLine(to: CGPoint(x: cardX + rightCardW, y: cardY + cardH - cardRadius))
            unifiedPath.addArc(withCenter: CGPoint(x: cardX + rightCardW - cardRadius, y: cardY + cardH - cardRadius), radius: cardRadius, startAngle: 0, endAngle: .pi * 0.5, clockwise: true)
            unifiedPath.addLine(to: CGPoint(x: cardX + cardRadius, y: cardY + cardH))
            unifiedPath.addArc(withCenter: CGPoint(x: cardX + cardRadius, y: cardY + cardH - cardRadius), radius: cardRadius, startAngle: .pi * 0.5, endAngle: .pi, clockwise: true)
            unifiedPath.close()
            darkBg.setFill()
            unifiedPath.fill()

            let lensRect = CGRect(
                x: badgeRect.minX + pad * 0.45,
                y: badgeRect.midY - lensSize / 2,
                width: lensSize,
                height: lensSize
            )
            cg.saveGState()
            UIBezierPath(roundedRect: lensRect, cornerRadius: lensSize * 0.22).addClip()
            UIColor(red: 56/255, green: 189/255, blue: 248/255, alpha: 1).setFill()
            cg.fill(lensRect)
            UIColor(red: 34/255, green: 197/255, blue: 94/255, alpha: 1).setFill()
            cg.fill(CGRect(x: lensRect.minX, y: lensRect.minY + lensSize * 0.45, width: lensSize * 0.65, height: lensSize * 0.55))
            UIColor(red: 250/255, green: 204/255, blue: 21/255, alpha: 1).setFill()
            cg.fill(CGRect(x: lensRect.minX + lensSize * 0.58, y: lensRect.minY + lensSize * 0.55, width: lensSize * 0.42, height: lensSize * 0.45))
            UIColor.white.setFill()
            UIBezierPath(ovalIn: lensRect.insetBy(dx: lensSize * 0.16, dy: lensSize * 0.16)).fill()
            UIColor(red: 15/255, green: 23/255, blue: 42/255, alpha: 1).setFill()
            UIBezierPath(ovalIn: lensRect.insetBy(dx: lensSize * 0.26, dy: lensSize * 0.26)).fill()
            cg.restoreGState()

            (badgeText as NSString).draw(
                at: CGPoint(
                    x: lensRect.maxX + pad * 0.35,
                    y: badgeRect.midY - badgeTextSize.height / 2
                ),
                withAttributes: badgeAttrs
            )

            // 2. Separate Mini Satellite Map (bottom-left)
            let mapX = pad
            let mapY = cardY
            let mapRect = CGRect(x: mapX, y: mapY, width: mapW, height: mapH)
            let mapPath = UIBezierPath(roundedRect: mapRect, cornerRadius: cardRadius)

            cg.saveGState()
            mapPath.addClip()
            if let mapImage {
                mapImage.draw(in: mapRect)
            } else {
                UIColor(red: 0.08, green: 0.10, blue: 0.15, alpha: 1).setFill()
                cg.fill(mapRect)
                UIColor.white.withAlphaComponent(0.14).setStroke()
                cg.setLineWidth(1)
                let step = mapW / 4
                for i in 1..<4 {
                    cg.move(to: CGPoint(x: mapX + CGFloat(i) * step, y: mapY))
                    cg.addLine(to: CGPoint(x: mapX + CGFloat(i) * step, y: mapY + mapH))
                    cg.move(to: CGPoint(x: mapX, y: mapY + CGFloat(i) * step))
                    cg.addLine(to: CGPoint(x: mapX + mapW, y: mapY + CGFloat(i) * step))
                }
                cg.strokePath()
            }
            // Teardrop GPS pin with tip at exact center (mapRect.midX, mapRect.midY)
            let pinSize = mapW * 0.28
            let cx = mapRect.midX
            let cy = mapRect.midY
            let headY = cy - pinSize * 0.68
            let pinPath = UIBezierPath()
            pinPath.addArc(withCenter: CGPoint(x: cx, y: headY), radius: pinSize * 0.34, startAngle: .pi, endAngle: 0, clockwise: true)
            pinPath.addCurve(to: CGPoint(x: cx, y: cy), controlPoint1: CGPoint(x: cx + pinSize * 0.34, y: cy - pinSize * 0.41), controlPoint2: CGPoint(x: cx, y: cy))
            pinPath.addCurve(to: CGPoint(x: cx - pinSize * 0.34, y: headY), controlPoint1: CGPoint(x: cx, y: cy), controlPoint2: CGPoint(x: cx - pinSize * 0.34, y: cy - pinSize * 0.41))
            pinPath.close()
            UIColor(red: 239/255, green: 68/255, blue: 68/255, alpha: 1).setFill()
            UIColor.white.setStroke()
            pinPath.lineWidth = max(1.5, pinSize * 0.12)
            pinPath.fill()
            pinPath.stroke()
            UIColor(red: 127/255, green: 29/255, blue: 29/255, alpha: 1).setFill()
            UIBezierPath(ovalIn: CGRect(x: cx - pinSize * 0.12, y: headY - pinSize * 0.12, width: pinSize * 0.24, height: pinSize * 0.24)).fill()
            cg.restoreGState()

            // 5. Right Metadata Text Block (compact & never overflows bottom)
            let textX = cardX + round(pad * 0.65)
            let textMaxW = rightCardW - round(pad * 1.3)
            let titleSize = max(13, round(cardH * 0.132))
            let bodySize = max(9, round(cardH * 0.088))

            let titleStyle = NSMutableParagraphStyle()
            titleStyle.lineBreakMode = .byWordWrapping
            let bodyStyle = NSMutableParagraphStyle()
            bodyStyle.lineBreakMode = .byTruncatingTail
            let addrStyle = NSMutableParagraphStyle()
            addrStyle.lineBreakMode = .byWordWrapping

            let shadow = makeTextShadow()
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: titleSize, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: titleStyle,
                .shadow: shadow
            ]
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: bodySize, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.96),
                .paragraphStyle: addrStyle,
                .shadow: shadow
            ]
            let monoAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: bodySize, weight: .semibold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.96),
                .paragraphStyle: bodyStyle,
                .shadow: shadow
            ]

            let regionText = "\(location?.regionTitle ?? "Lokasi Perangkat, Indonesia") 🇮🇩"
            let addrText = location?.fullAddress ?? "Koordinat GPS perangkat"
            let coordsText: String
            if let location {
                coordsText = String(format: "Lat %.6f, Long %.6f", location.latitude, location.longitude)
            } else {
                coordsText = "Lat -, Long -"
            }
            let timestampText = PrayerDetector.formatWatermarkTimestamp(capturedAt)
            let rawNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
            let safeNote = (rawNote.isEmpty || rawNote == "Captured by GPS Map Hanan")
                ? "Captured by GPS Map Camera"
                : rawNote
            let noteText = "Note : \(safeNote)"

            var cursorY = cardY + round(cardH * 0.065)
            (regionText as NSString).draw(
                in: CGRect(x: textX, y: cursorY, width: textMaxW, height: titleSize * 2.15),
                withAttributes: titleAttrs
            )
            cursorY += titleSize * 2.12

            (addrText as NSString).draw(
                in: CGRect(x: textX, y: cursorY, width: textMaxW, height: bodySize * 2.22),
                withAttributes: bodyAttrs
            )
            cursorY += bodySize * 2.20

            (coordsText as NSString).draw(
                in: CGRect(x: textX, y: cursorY, width: textMaxW, height: bodySize * 1.2),
                withAttributes: monoAttrs
            )
            cursorY += bodySize * 1.15

            (timestampText as NSString).draw(
                in: CGRect(x: textX, y: cursorY, width: textMaxW, height: bodySize * 1.2),
                withAttributes: monoAttrs
            )
            cursorY += bodySize * 1.22

            (noteText as NSString).draw(
                in: CGRect(x: textX, y: cursorY, width: textMaxW, height: bodySize * 1.35),
                withAttributes: bodyAttrs
            )
        }
    }

    private static func drawFrostedPill(
        cg: CGContext,
        rect: CGRect,
        radius: CGFloat,
        fillAlpha: CGFloat = 0.58
    ) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        cg.saveGState()
        UIColor(red: 0.08, green: 0.11, blue: 0.17, alpha: fillAlpha).setFill()
        path.fill()
        UIColor.white.withAlphaComponent(0.45).setStroke()
        path.lineWidth = 1.5
        path.stroke()
        cg.restoreGState()
    }

    private static func makeTextShadow() -> NSShadow {
        let s = NSShadow()
        s.shadowColor = UIColor.black.withAlphaComponent(0.8)
        s.shadowBlurRadius = 4
        s.shadowOffset = CGSize(width: 0, height: 1)
        return s
    }
}

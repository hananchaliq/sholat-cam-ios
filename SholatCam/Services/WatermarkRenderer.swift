import CoreGraphics
import Foundation
import UIKit

enum WatermarkRenderer {
    static let maxJPEGBytes = 980_000

    static func render(
        sourceImage: UIImage,
        location: LocationInfo?,
        capturedAt: Date,
        note: String,
        aspectRatio: AspectRatioOption = .square,
        applyWatermark: Bool = true
    ) async -> Data {
        // Downsample first (scale = 1.0) so 12MP-48MP iPhone photos never OOM during orientation normalization
        let prepared = prepareNormalizedAndCropped(sourceImage, aspectRatio: aspectRatio, maxEdge: 1440)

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
            let cardH = round(min(size.height * 0.225, cardW * 0.30))
            let mapSize = round(cardH * 0.92)
            let gap = round(pad * 0.65)
            let cardX = pad + mapSize + gap
            let rightCardW = cardW - mapSize - gap
            let cardY = size.height - pad - cardH
            let cardRadius = round(pad * 0.75)

            // 1. Badge ("GPS Map Camera") above right edge of card
            let badgeFontSize = max(11, round(cardH * 0.095))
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
                y: cardY - badgeH - pad * 0.2,
                width: badgeW,
                height: badgeH
            )
            let darkBg = UIColor(red: 20/255, green: 18/255, blue: 16/255, alpha: 0.74)
            darkBg.setFill()
            UIBezierPath(roundedRect: badgeRect, cornerRadius: round(badgeH * 0.28)).fill()

            let lensRect = CGRect(
                x: badgeRect.minX + pad * 0.5,
                y: badgeRect.midY - lensSize / 2,
                width: lensSize,
                height: lensSize
            )
            UIColor(white: 0.9, alpha: 1).setFill()
            UIBezierPath(roundedRect: lensRect, cornerRadius: lensSize * 0.25).fill()
            UIColor.systemBlue.setFill()
            UIBezierPath(ovalIn: lensRect.insetBy(dx: lensSize * 0.18, dy: lensSize * 0.18)).fill()
            UIColor(red: 15/255, green: 23/255, blue: 42/255, alpha: 1).setFill()
            UIBezierPath(ovalIn: lensRect.insetBy(dx: lensSize * 0.32, dy: lensSize * 0.32)).fill()

            (badgeText as NSString).draw(
                at: CGPoint(
                    x: lensRect.maxX + pad * 0.4,
                    y: badgeRect.midY - badgeTextSize.height / 2
                ),
                withAttributes: badgeAttrs
            )

            // 2. Main Dark Translucent Bottom-Right Card
            let cardRect = CGRect(x: cardX, y: cardY, width: rightCardW, height: cardH)
            darkBg.setFill()
            UIBezierPath(roundedRect: cardRect, cornerRadius: cardRadius).fill()

            // 3. Separate Mini Satellite Map (bottom-left)
            let mapX = pad
            let mapY = cardY + round((cardH - mapSize) / 2)
            let mapRect = CGRect(x: mapX, y: mapY, width: mapSize, height: mapSize)
            let mapPath = UIBezierPath(roundedRect: mapRect, cornerRadius: round(pad * 0.5))

            cg.saveGState()
            mapPath.addClip()
            if let mapImage {
                mapImage.draw(in: mapRect)
            } else {
                UIColor(red: 0.08, green: 0.10, blue: 0.15, alpha: 1).setFill()
                cg.fill(mapRect)
                UIColor.white.withAlphaComponent(0.14).setStroke()
                cg.setLineWidth(1)
                let step = mapSize / 4
                for i in 1..<4 {
                    cg.move(to: CGPoint(x: mapX + CGFloat(i) * step, y: mapY))
                    cg.addLine(to: CGPoint(x: mapX + CGFloat(i) * step, y: mapY + mapSize))
                    cg.move(to: CGPoint(x: mapX, y: mapY + CGFloat(i) * step))
                    cg.addLine(to: CGPoint(x: mapX + mapSize, y: mapY + CGFloat(i) * step))
                }
                cg.strokePath()
            }
            let pinRadius = mapSize * 0.11
            let pinCenter = CGPoint(x: mapRect.midX, y: mapRect.midY)
            UIColor.systemRed.setFill()
            UIColor.white.setStroke()
            let pinCircle = UIBezierPath(
                arcCenter: pinCenter,
                radius: pinRadius,
                startAngle: 0,
                endAngle: .pi * 2,
                clockwise: true
            )
            pinCircle.lineWidth = max(2, mapSize * 0.025)
            pinCircle.fill()
            pinCircle.stroke()
            cg.restoreGState()

            UIColor.white.withAlphaComponent(0.55).setStroke()
            mapPath.lineWidth = max(1.5, size.width * 0.002)
            mapPath.stroke()

            // 5. Right Metadata Text Block (width-aware sizing so timestamp never truncates)
            let textX = mapRect.maxX + round(pad * 0.7)
            let textMaxW = cardRect.maxX - textX - round(pad * 0.55)
            let titleSize = max(13, round(min(cardH * 0.135, textMaxW * 0.052)))
            let bodySize = max(10, round(min(cardH * 0.09, textMaxW * 0.036)))

            let titleStyle = NSMutableParagraphStyle()
            titleStyle.lineBreakMode = .byTruncatingTail
            let bodyStyle = NSMutableParagraphStyle()
            bodyStyle.lineBreakMode = .byTruncatingTail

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
                .paragraphStyle: bodyStyle,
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
            let noteText = "Note : \(note)"

            var cursorY = cardY + round(pad * 0.55)
            (regionText as NSString).draw(
                in: CGRect(x: textX, y: cursorY, width: textMaxW, height: titleSize * 1.35),
                withAttributes: titleAttrs
            )
            cursorY += titleSize * 1.32

            (addrText as NSString).draw(
                in: CGRect(x: textX, y: cursorY, width: textMaxW, height: bodySize * 2.5),
                withAttributes: bodyAttrs
            )
            cursorY += bodySize * 2.45

            (coordsText as NSString).draw(
                in: CGRect(x: textX, y: cursorY, width: textMaxW, height: bodySize * 1.35),
                withAttributes: monoAttrs
            )
            cursorY += bodySize * 1.32

            (timestampText as NSString).draw(
                in: CGRect(x: textX, y: cursorY, width: textMaxW, height: bodySize * 1.35),
                withAttributes: monoAttrs
            )
            cursorY += bodySize * 1.32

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

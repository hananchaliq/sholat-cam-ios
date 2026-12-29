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
            let cardX = pad
            let cardY = size.height - pad - cardH
            let cardRadius = round(pad * 0.85)
            let mapSize = round(cardH * 0.84)

            // 1. Top-left brand pill ("sholat.naan.my.id")
            let siteFontSize = max(12, round(size.width * 0.021))
            let siteFont = UIFont.systemFont(ofSize: siteFontSize, weight: .semibold)
            let siteAttrs: [NSAttributedString.Key: Any] = [
                .font: siteFont,
                .foregroundColor: UIColor.white,
                .shadow: makeTextShadow()
            ]
            let siteText = "sholat.naan.my.id"
            let siteSize = (siteText as NSString).size(withAttributes: siteAttrs)
            let sitePillRect = CGRect(
                x: pad,
                y: pad,
                width: siteSize.width + pad * 1.6,
                height: siteSize.height + pad * 0.7
            )
            drawFrostedPill(cg: cg, rect: sitePillRect, radius: sitePillRect.height / 2)
            (siteText as NSString).draw(
                at: CGPoint(
                    x: sitePillRect.minX + pad * 0.8,
                    y: sitePillRect.midY - siteSize.height / 2
                ),
                withAttributes: siteAttrs
            )

            // 2. Badge pill ("GPS Map Hanan") above right edge of card
            let badgeFontSize = max(11, round(cardH * 0.095))
            let badgeFont = UIFont.systemFont(ofSize: badgeFontSize, weight: .semibold)
            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: badgeFont,
                .foregroundColor: UIColor.white,
                .shadow: makeTextShadow()
            ]
            let badgeText = "GPS Map Camera"
            let badgeTextSize = (badgeText as NSString).size(withAttributes: badgeAttrs)
            let badgeH = badgeTextSize.height + pad * 0.55
            let badgeW = badgeTextSize.width + pad * 1.4
            let badgeRect = CGRect(
                x: cardX + cardW - badgeW,
                y: cardY - badgeH - pad * 0.35,
                width: badgeW,
                height: badgeH
            )
            drawFrostedPill(cg: cg, rect: badgeRect, radius: badgeH / 2)
            (badgeText as NSString).draw(
                at: CGPoint(
                    x: badgeRect.midX - badgeTextSize.width / 2,
                    y: badgeRect.midY - badgeTextSize.height / 2
                ),
                withAttributes: badgeAttrs
            )

            // 3. Main Liquid Glass Bottom Card
            let cardRect = CGRect(x: cardX, y: cardY, width: cardW, height: cardH)
            drawFrostedPill(cg: cg, rect: cardRect, radius: cardRadius, fillAlpha: 0.64)

            // 4. Mini Satellite Map (left)
            let mapX = cardX + round(pad * 0.55)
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

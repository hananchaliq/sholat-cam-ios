import CoreGraphics
import Foundation
import SwiftUI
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
            finalImage = await drawGPSMapWatermark(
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

    @MainActor
    private static func drawGPSMapWatermark(
        on image: UIImage,
        mapImage: UIImage?,
        location: LocationInfo?,
        capturedAt: Date,
        note: String
    ) -> UIImage {
        let size = image.size
        let pad = round(size.width * 0.029)
        let overlayView = GPSWatermarkOverlayView(
            location: location,
            timestampText: PrayerDetector.formatWatermarkTimestamp(capturedAt),
            note: note,
            mapImage: mapImage,
            containerWidth: size.width
        )
        let swiftUIRenderer = ImageRenderer(content: overlayView)
        swiftUIRenderer.scale = 1.0
        let overlayImage = swiftUIRenderer.uiImage

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
            if let overlayImage {
                let drawX = round((size.width - overlayImage.size.width) / 2)
                let drawY = size.height - pad - overlayImage.size.height
                overlayImage.draw(in: CGRect(
                    x: drawX,
                    y: drawY,
                    width: overlayImage.size.width,
                    height: overlayImage.size.height
                ))
            }
        }
    }
}

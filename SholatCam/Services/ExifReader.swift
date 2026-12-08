import Foundation
import ImageIO

struct ExifMetadata: Sendable {
    let capturedAt: Date
    let hasExifDate: Bool
    let latitude: Double?
    let longitude: Double?
}

enum ExifReader {
    static func extract(from data: Data) -> ExifMetadata {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return ExifMetadata(capturedAt: Date(), hasExifDate: false, latitude: nil, longitude: nil)
        }

        var parsedDate: Date?
        if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any] {
            let rawDate = (exif[kCGImagePropertyExifDateTimeOriginal] as? String)
                ?? (exif[kCGImagePropertyExifDateTimeDigitized] as? String)
            if let rawDate {
                parsedDate = parseExifDateString(rawDate)
            }
        }
        if parsedDate == nil,
           let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any],
           let rawDate = tiff[kCGImagePropertyTIFFDateTime] as? String {
            parsedDate = parseExifDateString(rawDate)
        }

        var lat: Double?
        var lng: Double?
        if let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any],
           let rawLat = gps[kCGImagePropertyGPSLatitude] as? Double,
           let rawLng = gps[kCGImagePropertyGPSLongitude] as? Double {
            let latRef = (gps[kCGImagePropertyGPSLatitudeRef] as? String)?.uppercased() ?? "N"
            let lngRef = (gps[kCGImagePropertyGPSLongitudeRef] as? String)?.uppercased() ?? "E"
            lat = latRef == "S" ? -abs(rawLat) : abs(rawLat)
            lng = lngRef == "W" ? -abs(rawLng) : abs(rawLng)
        }

        return ExifMetadata(
            capturedAt: parsedDate ?? Date(),
            hasExifDate: parsedDate != nil,
            latitude: lat,
            longitude: lng
        )
    }

    private static func parseExifDateString(_ raw: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: raw.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

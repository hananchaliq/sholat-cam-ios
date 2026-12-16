import Foundation

enum QiblaCalculator {
    static let kaabaLatitude = 21.422487
    static let kaabaLongitude = 39.826206
    private static let earthRadiusKm = 6371.0088

    private static func toRadians(_ deg: Double) -> Double {
        deg * .pi / 180.0
    }

    private static func toDegrees(_ rad: Double) -> Double {
        rad * 180.0 / .pi
    }

    /// Great-Circle initial bearing (0..<360°, clockwise from True North) to the Ka'bah.
    static func bearing(latitude: Double, longitude: Double) -> Double {
        let phi1 = toRadians(latitude)
        let phi2 = toRadians(kaabaLatitude)
        let dLambda = toRadians(kaabaLongitude - longitude)

        let y = sin(dLambda) * cos(phi2)
        let x = cos(phi1) * sin(phi2) - sin(phi1) * cos(phi2) * cos(dLambda)
        let raw = (toDegrees(atan2(y, x)) + 360.0).truncatingRemainder(dividingBy: 360.0)
        return raw.isFinite ? raw : 295.0
    }

    /// Haversine distance in kilometers to Makkah.
    static func distanceToKaabaKm(latitude: Double, longitude: Double) -> Int {
        let dLat = toRadians(kaabaLatitude - latitude)
        let dLng = toRadians(kaabaLongitude - longitude)
        let sinLat = sin(dLat / 2.0)
        let sinLng = sin(dLng / 2.0)
        let a = sinLat * sinLat + cos(toRadians(latitude)) * cos(toRadians(kaabaLatitude)) * sinLng * sinLng
        let c = 2.0 * atan2(sqrt(a), sqrt(max(0.0, 1.0 - a)))
        return Int((earthRadiusKm * c).rounded())
    }

    /// Shortest signed angular delta in (-180, 180]. Positive = turn clockwise.
    static func shortestAngleDelta(from currentHeading: Double, to targetBearing: Double) -> Double {
        let shifted = (targetBearing - currentHeading + 540.0).truncatingRemainder(dividingBy: 360.0)
        let normalized = shifted < 0 ? shifted + 360.0 : shifted
        let diff = normalized - 180.0
        return diff == -180.0 ? 180.0 : diff
    }

    static func isAligned(currentHeading: Double, qiblaBearing: Double, toleranceDeg: Double = 3.5) -> Bool {
        abs(shortestAngleDelta(from: currentHeading, to: qiblaBearing)) <= toleranceDeg
    }

    static func cardinalDirection(for bearing: Double) -> String {
        let dirs = ["U", "TL", "T", "TG", "S", "BD", "B", "BL"]
        let normalized = ((bearing.truncatingRemainder(dividingBy: 360.0)) + 360.0).truncatingRemainder(dividingBy: 360.0)
        let idx = Int((normalized / 45.0).rounded()) % 8
        return dirs[idx]
    }
}

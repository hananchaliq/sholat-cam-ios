import XCTest
@testable import SholatCam

final class QiblaCalculatorTests: XCTestCase {
    func testBearingForEndeAndJakarta() {
        let ende = QiblaCalculator.bearing(latitude: -8.8432, longitude: 121.6623)
        XCTAssertGreaterThan(ende, 291.0)
        XCTAssertLessThan(ende, 295.0)

        let jakarta = QiblaCalculator.bearing(latitude: -6.2088, longitude: 106.8456)
        XCTAssertGreaterThan(jakarta, 294.0)
        XCTAssertLessThan(jakarta, 297.0)
        XCTAssertEqual(QiblaCalculator.cardinalDirection(for: jakarta), "BL")
        XCTAssertEqual(QiblaCalculator.cardinalDirection(for: 270.0), "B")
    }

    func testDistanceToKaabaKm() {
        let jakartaKm = QiblaCalculator.distanceToKaabaKm(latitude: -6.2088, longitude: 106.8456)
        XCTAssertTrue((7800...8100).contains(jakartaKm))

        let endeKm = QiblaCalculator.distanceToKaabaKm(latitude: -8.8432, longitude: 121.6623)
        XCTAssertTrue((9300...9800).contains(endeKm))
    }

    func testWrapAroundDeltaAndAlignmentLock() {
        XCTAssertEqual(QiblaCalculator.shortestAngleDelta(from: 355.0, to: 5.0), 10.0, accuracy: 0.001)
        XCTAssertEqual(QiblaCalculator.shortestAngleDelta(from: 5.0, to: 355.0), -10.0, accuracy: 0.001)
        XCTAssertTrue(QiblaCalculator.isAligned(currentHeading: 293.0, qiblaBearing: 295.0))
        XCTAssertFalse(QiblaCalculator.isAligned(currentHeading: 290.0, qiblaBearing: 295.0))
        XCTAssertTrue(QiblaCalculator.isAligned(currentHeading: 359.0, qiblaBearing: 1.0))
    }
}

import XCTest
@testable import SholatCam

final class CameraAspectRatioPersistenceTests: XCTestCase {
    private var suiteName: String!
    private var isolatedDefaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "id.my.naan.sholatcam.tests.\(UUID().uuidString)"
        isolatedDefaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        if let suiteName {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }
        isolatedDefaults = nil
        suiteName = nil
        super.tearDown()
    }

    @MainActor
    func testDefaultsToSquareWhenNoSavedPreferenceExists() {
        let state = AppState(userDefaults: isolatedDefaults)
        XCTAssertEqual(state.cameraAspectRatio, .square)
    }

    @MainActor
    func testPersistsLastUsedCameraAspectRatioAcrossAppRestarts() {
        let firstSession = AppState(userDefaults: isolatedDefaults)
        firstSession.cameraAspectRatio = .portrait34
        XCTAssertEqual(
            isolatedDefaults.string(forKey: AppState.aspectRatioKey),
            AspectRatioOption.portrait34.rawValue
        )

        let secondSession = AppState(userDefaults: isolatedDefaults)
        XCTAssertEqual(secondSession.cameraAspectRatio, .portrait34)

        secondSession.cameraAspectRatio = .tall916
        let thirdSession = AppState(userDefaults: isolatedDefaults)
        XCTAssertEqual(thirdSession.cameraAspectRatio, .tall916)
    }
}

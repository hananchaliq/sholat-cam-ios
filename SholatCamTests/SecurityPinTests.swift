import XCTest
@testable import SholatCam

final class SecurityPinTests: XCTestCase {
    func testDefaultPinIs10101AndValid() {
        XCTAssertEqual(PinPolicy.defaultPin, "10101")
        XCTAssertEqual(PinPolicy.validateFormat(PinPolicy.defaultPin), .valid)
    }

    func testValidatesPinLengthAndNumericOnly() {
        XCTAssertEqual(PinPolicy.validateFormat("123"), .invalidLength)
        XCTAssertEqual(PinPolicy.validateFormat("1234567"), .invalidLength)
        XCTAssertEqual(PinPolicy.validateFormat("12ab"), .nonNumeric)
        XCTAssertEqual(PinPolicy.validateFormat("2026"), .valid)
        XCTAssertEqual(PinPolicy.validateFormat("101010"), .valid)
    }

    func testPinChangeValidationRules() {
        XCTAssertEqual(
            PinPolicy.validateChange(currentInput: "00000", storedPin: "10101", newPin: "24680", confirmPin: "24680"),
            .wrongCurrentPin
        )
        XCTAssertEqual(
            PinPolicy.validateChange(currentInput: "10101", storedPin: "10101", newPin: "24680", confirmPin: "24689"),
            .mismatch
        )
        XCTAssertEqual(
            PinPolicy.validateChange(currentInput: "10101", storedPin: "10101", newPin: "24680", confirmPin: "24680"),
            .valid
        )
    }
}

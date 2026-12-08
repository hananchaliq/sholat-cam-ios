import Foundation
import LocalAuthentication
import Security

enum PinValidationResult: Equatable, Sendable {
    case valid
    case invalidLength
    case nonNumeric
    case mismatch
    case wrongCurrentPin
    case storageError

    var message: String {
        switch self {
        case .valid: return "PIN valid"
        case .invalidLength: return "PIN harus terdiri dari 4 sampai 6 digit angka."
        case .nonNumeric: return "PIN hanya boleh berisi angka 0–9."
        case .mismatch: return "Konfirmasi PIN baru tidak cocok."
        case .wrongCurrentPin: return "PIN lama tidak sesuai."
        case .storageError: return "Gagal menyimpan PIN ke Keychain iOS. Coba lagi."
        }
    }
}

enum PinPolicy {
    static let defaultPin = "10101"
    static let minLength = 4
    static let maxLength = 6

    static func validateFormat(_ pin: String) -> PinValidationResult {
        guard pin.count >= minLength && pin.count <= maxLength else {
            return .invalidLength
        }
        guard pin.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            return .nonNumeric
        }
        return .valid
    }

    static func validateChange(
        currentInput: String,
        storedPin: String,
        newPin: String,
        confirmPin: String
    ) -> PinValidationResult {
        guard currentInput == storedPin else { return .wrongCurrentPin }
        let format = validateFormat(newPin)
        guard format == .valid else { return format }
        guard newPin == confirmPin else { return .mismatch }
        return .valid
    }
}

enum BiometricAuthOutcome: Equatable, Sendable {
    case success
    case fallbackToPin(reason: String?)
    case unavailable
}

enum BiometricKind: Equatable, Sendable {
    case faceID
    case touchID
    case opticID
    case none

    var displayName: String {
        switch self {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        case .none: return "Biometrik"
        }
    }

    var systemImage: String {
        switch self {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        case .opticID: return "opticid"
        case .none: return "lock.shield"
        }
    }
}

final class KeychainSecurityService: @unchecked Sendable {
    static let shared = KeychainSecurityService()

    private let service = "id.my.naan.sholatcam.security"
    private let pinAccount = "app_pin_v1"
    private let faceIDPrefKey = "sholatcam_faceid_enabled_v1"

    private init() {}

    var faceIDEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: faceIDPrefKey) == nil {
                return true // Default ON: Face ID runs first on iPhone
            }
            return UserDefaults.standard.bool(forKey: faceIDPrefKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: faceIDPrefKey)
        }
    }

    /// Reads the stored PIN strictly from iOS Keychain; falls back to default "10101" ONLY when no custom PIN exists yet (`errSecItemNotFound`).
    func loadPin() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pinAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecSuccess,
           let data = result as? Data,
           let pin = String(data: data, encoding: .utf8),
           PinPolicy.validateFormat(pin) == .valid {
            return pin
        }

        if status == errSecItemNotFound {
            return PinPolicy.defaultPin
        }

        // Non-ItemNotFound Keychain error: fail closed (do NOT silently revert to default "10101")
        return nil
    }

    func activePinLength() -> Int {
        loadPin()?.count ?? PinPolicy.defaultPin.count
    }

    /// Updates existing Keychain item atomically (no pre-delete data loss); creates on `errSecItemNotFound`.
    @discardableResult
    func savePin(_ pin: String) -> Bool {
        guard PinPolicy.validateFormat(pin) == .valid,
              let data = pin.data(using: .utf8) else {
            return false
        }

        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pinAccount
        ]
        let attributesToUpdate: [String: Any] = [
            kSecValueData as String: data
        ]

        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributesToUpdate as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }

        if updateStatus == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
        }

        return false
    }

    func verifyPin(_ input: String) -> Bool {
        guard let stored = loadPin() else { return false }
        return input == stored
    }

    func changePin(current: String, newPin: String, confirmPin: String) -> PinValidationResult {
        guard let stored = loadPin() else { return .storageError }
        let validation = PinPolicy.validateChange(
            currentInput: current,
            storedPin: stored,
            newPin: newPin,
            confirmPin: confirmPin
        )
        guard validation == .valid else { return validation }
        guard savePin(newPin) else { return .storageError }
        return .valid
    }

    func availableBiometricKind() -> BiometricKind {
        let context = LAContext()
        var error: NSError?
        let canEval = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        let isLockout = (error as? LAError)?.code == .biometryLockout
        guard canEval || isLockout else {
            return .none
        }
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        case .opticID: return .opticID
        default: return .none
        }
    }

    /// Evaluates Apple native Face ID / Touch ID (iOS automatically runs Apple's default attempts
    /// before failing or allowing the user to tap "Gunakan PIN" to slide into the PIN screen).
    func evaluateBiometrics() async -> BiometricAuthOutcome {
        let context = LAContext()
        context.localizedFallbackTitle = "Gunakan PIN"
        context.localizedCancelTitle = "Masukkan PIN"

        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError) else {
            if let laErr = authError as? LAError, laErr.code == .biometryLockout {
                return .fallbackToPin(reason: "Face ID terkunci sementara setelah beberapa percobaan. Masukkan PIN SholatCam.")
            }
            return .unavailable
        }

        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "Buka jurnal ibadah SholatCam"
            ) { success, error in
                if success {
                    continuation.resume(returning: .success)
                    return
                }
                let laCode = (error as? LAError)?.code
                let message: String?
                switch laCode {
                case .biometryLockout:
                    message = "Face ID terkunci sementara. Masukkan PIN SholatCam."
                case .authenticationFailed:
                    message = "Face ID tidak dikenali. Silakan masukkan PIN."
                case .userFallback, .userCancel, .systemCancel:
                    message = nil
                default:
                    message = "Gunakan PIN untuk melanjutkan."
                }
                continuation.resume(returning: .fallbackToPin(reason: message))
            }
        }
    }
}

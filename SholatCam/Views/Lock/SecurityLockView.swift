import SwiftUI

struct SecurityLockView: View {
    let palette: ThemePalette
    let onUnlock: () -> Void

    private enum LockStage {
        case biometric
        case pin
    }

    @State private var stage: LockStage = .biometric
    @State private var biometricKind: BiometricKind = .none
    @State private var isEvaluatingBiometrics = false
    @State private var statusHint: String?

    @State private var enteredPin = ""
    @State private var storedPinLength = 5
    @State private var isErrorShaking = false
    @State private var shakeOffset: CGFloat = 0

    var body: some View {
        ZStack {
            palette.base60.ignoresSafeArea()

            VStack {
                Spacer()

                ZStack {
                    if stage == .biometric {
                        biometricCard
                            .transition(
                                .asymmetric(
                                    insertion: .opacity.combined(with: .scale(scale: 0.96)),
                                    removal: .move(edge: .leading).combined(with: .opacity)
                                )
                            )
                    } else {
                        pinKeypadCard
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity
                                )
                            )
                    }
                }
                .padding(.horizontal, 22)

                Spacer()
            }
        }
        .task {
            storedPinLength = KeychainSecurityService.shared.activePinLength()
            biometricKind = KeychainSecurityService.shared.availableBiometricKind()

            if KeychainSecurityService.shared.faceIDEnabled && biometricKind != .none {
                stage = .biometric
                await runBiometricAuth()
            } else {
                stage = .pin
            }
        }
    }

    private var biometricCard: some View {
        VStack(spacing: 24) {
            SholatCamLogoView(palette: palette, size: 64)

            VStack(spacing: 8) {
                Label("Akses Jurnal Pribadi", systemImage: "lock.shield.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(palette.accent10)

                Text("Membuka dengan \(biometricKind.displayName)")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Verifikasi \(biometricKind.displayName) akan otomatis beralih ke PIN jika tidak dikenali.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.textMuted)
                    .multilineTextAlignment(.center)
            }

            ZStack {
                Circle()
                    .fill(palette.accentSoft)
                    .frame(width: 84, height: 84)
                    .scaleEffect(isEvaluatingBiometrics ? 1.08 : 0.96)
                    .animation(
                        isEvaluatingBiometrics
                            ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true)
                            : .default,
                        value: isEvaluatingBiometrics
                    )

                Image(systemName: biometricKind.systemImage)
                    .font(.system(size: 36, weight: .medium))
                    .foregroundStyle(palette.accent10)
            }

            VStack(spacing: 10) {
                Button {
                    Task { await runBiometricAuth() }
                } label: {
                    Label("Pindai \(biometricKind.displayName)", systemImage: biometricKind.systemImage)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.accentForeground)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(palette.accent10))
                }
                .buttonStyle(.plain)
                .disabled(isEvaluatingBiometrics)

                Button {
                    Haptics.light()
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                        stage = .pin
                    }
                } label: {
                    Text("Gunakan PIN SholatCam")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 30)
        .frame(maxWidth: 372)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

    private var pinKeypadCard: some View {
        VStack(spacing: 24) {
            VStack(spacing: 12) {
                SholatCamLogoView(palette: palette, size: 58)

                VStack(spacing: 5) {
                    Label("Akses Jurnal Pribadi", systemImage: "lock.shield.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(palette.accent10)

                    Text("Masukkan PIN SholatCam")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)

                    Text(
                        isErrorShaking
                            ? "PIN tidak cocok, silakan coba lagi."
                            : (statusHint ?? "Ketuk \(storedPinLength) digit PIN untuk membuka")
                    )
                    .font(.system(size: 12.5, weight: isErrorShaking ? .semibold : .regular))
                    .foregroundStyle(isErrorShaking ? palette.danger : palette.textMuted)
                    .multilineTextAlignment(.center)
                }
            }

            // Dynamic PIN Dots
            HStack(spacing: 16) {
                ForEach(0..<storedPinLength, id: \.self) { idx in
                    let filled = idx < enteredPin.count
                    Circle()
                        .fill(
                            isErrorShaking
                                ? palette.danger
                                : (filled ? palette.accent10 : Color.clear)
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isErrorShaking
                                        ? palette.danger
                                        : (filled ? palette.accent10 : palette.borderStrong),
                                    lineWidth: 2
                                )
                        )
                        .frame(width: 14, height: 14)
                        .scaleEffect(filled ? 1.18 : 1.0)
                        .animation(.spring(response: 0.24, dampingFraction: 0.7), value: filled)
                }
            }
            .offset(x: shakeOffset)

            // Sculpted 3x4 iOS Numeric Keypad
            let rows: [[String]] = [
                ["1", "2", "3"],
                ["4", "5", "6"],
                ["7", "8", "9"],
                ["bio", "0", "del"]
            ]

            VStack(spacing: 12) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 12) {
                        ForEach(row, id: \.self) { key in
                            keypadCell(key)
                        }
                    }
                }
            }
            .frame(maxWidth: 272)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 28)
        .frame(maxWidth: 372)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

    @ViewBuilder
    private func keypadCell(_ key: String) -> some View {
        if key == "bio" {
            if KeychainSecurityService.shared.faceIDEnabled && biometricKind != .none {
                Button {
                    Haptics.light()
                    statusHint = nil
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                        stage = .biometric
                    }
                    Task { await runBiometricAuth() }
                } label: {
                    Image(systemName: biometricKind.systemImage)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(palette.accent10)
                        .frame(maxWidth: .infinity)
                        .frame(height: 62)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(palette.accentSoft)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Buka dengan \(biometricKind.displayName)")
            } else {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 62)
            }
        } else if key == "del" {
            Button {
                guard !enteredPin.isEmpty else { return }
                Haptics.light()
                enteredPin.removeLast()
            } label: {
                Image(systemName: "delete.left.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(palette.textMuted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 62)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(palette.base60)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
                            )
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hapus digit")
        } else {
            Button {
                handleDigitTap(key)
            } label: {
                Text(key)
                    .font(.system(size: 24, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 62)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(palette.base60)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
                            )
                    )
            }
            .buttonStyle(.plain)
        }
    }

    private func runBiometricAuth() async {
        guard !isEvaluatingBiometrics else { return }
        isEvaluatingBiometrics = true
        let outcome = await KeychainSecurityService.shared.evaluateBiometrics()
        isEvaluatingBiometrics = false

        switch outcome {
        case .success:
            Haptics.success()
            onUnlock()
        case .fallbackToPin(let reason):
            statusHint = reason
            Haptics.light()
            withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                stage = .pin
            }
        case .unavailable:
            withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                stage = .pin
            }
        }
    }

    private func handleDigitTap(_ digit: String) {
        guard !isErrorShaking, enteredPin.count < storedPinLength else { return }
        Haptics.light()
        enteredPin.append(digit)

        if enteredPin.count == storedPinLength {
            if KeychainSecurityService.shared.verifyPin(enteredPin) {
                Haptics.success()
                Task {
                    try? await Task.sleep(nanoseconds: 110_000_000)
                    onUnlock()
                }
            } else {
                triggerShakeError()
            }
        }
    }

    private func triggerShakeError() {
        Haptics.error()
        isErrorShaking = true
        let steps: [CGFloat] = [-11, 11, -8, 8, -4, 4, 0]
        Task {
            for offset in steps {
                withAnimation(.linear(duration: 0.055)) {
                    shakeOffset = offset
                }
                try? await Task.sleep(nanoseconds: 55_000_000)
            }
            try? await Task.sleep(nanoseconds: 180_000_000)
            isErrorShaking = false
            enteredPin = ""
        }
    }
}

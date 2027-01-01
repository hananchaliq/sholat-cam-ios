import SwiftUI

struct SecurityLockView: View {
    let palette: ThemePalette
    let onUnlock: () -> Void

    private enum LockStage {
        case biometric
        case pin
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage: LockStage = .biometric
    @State private var biometricKind: BiometricKind = .none
    @State private var isEvaluatingBiometrics = false
    @State private var pulseRing = false
    @State private var statusHint: String?

    @State private var enteredPin = ""
    @State private var storedPinLength = 5
    @State private var isErrorShaking = false
    @State private var shakeOffset: CGFloat = 0

    var body: some View {
        ZStack {
            NoirAmbientBackdrop(palette: palette)

            VStack(spacing: 0) {
                // Top Security Status Pill
                HStack(spacing: 7) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(palette.accent10)
                    Text("JURNAL PRIBADI · TERKUNCI")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(1.1)
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .noirGlassPill(palette: palette)
                .padding(.top, 20)

                Spacer(minLength: 16)

                ZStack {
                    if stage == .biometric {
                        biometricStageView
                            .transition(
                                .asymmetric(
                                    insertion: .opacity.combined(with: .scale(scale: 0.94)),
                                    removal: .move(edge: .leading).combined(with: .opacity)
                                )
                            )
                    } else {
                        pinStageView
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity.combined(with: .scale(scale: 0.95))
                                )
                            )
                    }
                }
                .padding(.horizontal, 24)

                Spacer(minLength: 24)
            }
        }
        .task {
            storedPinLength = KeychainSecurityService.shared.activePinLength()
            biometricKind = KeychainSecurityService.shared.availableBiometricKind()

            if !reduceMotion {
                withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                    pulseRing = true
                }
            }

            if KeychainSecurityService.shared.faceIDEnabled && biometricKind != .none {
                stage = .biometric
                await runBiometricAuth()
            } else {
                stage = .pin
            }
        }
    }

    private var biometricStageView: some View {
        VStack(spacing: 28) {
            ZStack {
                Circle()
                    .strokeBorder(palette.accent10.opacity(pulseRing ? 0.42 : 0.14), lineWidth: 1.4)
                    .frame(width: 144, height: 144)
                    .scaleEffect(pulseRing ? 1.12 : 0.94)

                Circle()
                    .fill(palette.accent10.opacity(0.10))
                    .frame(width: 110, height: 110)
                    .overlay(
                        Circle()
                            .strokeBorder(palette.accent10.opacity(0.45), lineWidth: 1.2)
                    )

                Image(systemName: biometricKind.systemImage)
                    .font(.system(size: 42, weight: .medium))
                    .foregroundStyle(palette.accent10)
                    .symbolEffect(.pulse, isActive: isEvaluatingBiometrics)
            }

            VStack(spacing: 8) {
                Text("Buka dengan \(biometricKind.displayName)")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Akses cepat ke jadwal, kamera GPS, dan arsip Google Docs kamu.")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(palette.textMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }

            VStack(spacing: 12) {
                Button {
                    Haptics.medium()
                    Task { await runBiometricAuth() }
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: biometricKind.systemImage)
                            .font(.system(size: 16, weight: .bold))
                        Text(isEvaluatingBiometrics ? "Memindai..." : "Pindai \(biometricKind.displayName)")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(palette.accentForeground)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Capsule().fill(palette.accent10))
                    .shadow(color: palette.accent10.opacity(0.32), radius: 14, y: 6)
                }
                .buttonStyle(TactileSpringButtonStyle())
                .disabled(isEvaluatingBiometrics)

                Button {
                    Haptics.light()
                    withAnimation(LivingMotion.liquid) {
                        stage = .pin
                    }
                } label: {
                    Text("Masukkan PIN SholatCam")
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .noirGlassPill(palette: palette)
                }
                .buttonStyle(TactileSpringButtonStyle())
            }
            .frame(maxWidth: 320)
        }
    }

    private var pinStageView: some View {
        VStack(spacing: 28) {
            VStack(spacing: 14) {
                SholatCamLogoView(palette: palette, size: 64)
                    .shadow(color: palette.accent10.opacity(0.22), radius: 18, y: 8)

                VStack(spacing: 5) {
                    Text("Masukkan PIN")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)

                    Text(
                        isErrorShaking
                            ? "PIN tidak cocok, coba lagi."
                            : (statusHint ?? "Ketuk \(storedPinLength) digit untuk membuka SholatCam")
                    )
                    .font(.system(size: 13, weight: isErrorShaking ? .semibold : .medium))
                    .foregroundStyle(isErrorShaking ? palette.danger : palette.textMuted)
                    .multilineTextAlignment(.center)
                }
            }

            // Luminous Solar Gold PIN Dots
            HStack(spacing: 18) {
                ForEach(0..<storedPinLength, id: \.self) { idx in
                    let filled = idx < enteredPin.count
                    ZStack {
                        if filled && !isErrorShaking {
                            Circle()
                                .fill(palette.accent10.opacity(0.32))
                                .frame(width: 26, height: 26)
                                .transition(.scale.combined(with: .opacity))
                        }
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
                                        lineWidth: 1.8
                                    )
                            )
                            .frame(width: 14, height: 14)
                            .scaleEffect(filled ? 1.15 : 1.0)
                    }
                    .frame(width: 26, height: 26)
                    .animation(LivingMotion.bouncy, value: filled)
                }
            }
            .offset(x: shakeOffset)

            // Full-Screen iOS 27 Circular Liquid Glass Keypad
            let rows: [[String]] = [
                ["1", "2", "3"],
                ["4", "5", "6"],
                ["7", "8", "9"],
                ["bio", "0", "del"]
            ]

            VStack(spacing: 14) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 20) {
                        ForEach(row, id: \.self) { key in
                            keypadCell(key)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func keypadCell(_ key: String) -> some View {
        if key == "bio" {
            if KeychainSecurityService.shared.faceIDEnabled && biometricKind != .none {
                Button {
                    Haptics.light()
                    statusHint = nil
                    withAnimation(LivingMotion.liquid) {
                        stage = .biometric
                    }
                    Task { await runBiometricAuth() }
                } label: {
                    Image(systemName: biometricKind.systemImage)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(palette.accent10)
                        .frame(width: 74, height: 74)
                        .background(
                            Circle()
                                .fill(palette.accentSoft)
                                .overlay(Circle().strokeBorder(palette.accent10.opacity(0.40), lineWidth: 1))
                        )
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
                .accessibilityLabel("Buka dengan \(biometricKind.displayName)")
            } else {
                Color.clear.frame(width: 74, height: 74)
            }
        } else if key == "del" {
            Button {
                guard !enteredPin.isEmpty else { return }
                Haptics.light()
                enteredPin.removeLast()
            } label: {
                Image(systemName: "delete.left.fill")
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(enteredPin.isEmpty ? palette.textMuted.opacity(0.45) : palette.textPrimary)
                    .frame(width: 74, height: 74)
                    .background(
                        Circle()
                            .fill(palette.surface30.opacity(0.85))
                            .overlay(Circle().strokeBorder(palette.borderSubtle, lineWidth: 0.9))
                    )
            }
            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
            .disabled(enteredPin.isEmpty)
            .accessibilityLabel("Hapus digit")
        } else {
            Button {
                handleDigitTap(key)
            } label: {
                Text(key)
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
                    .frame(width: 74, height: 74)
                    .background(
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [palette.elevated.opacity(0.95), palette.surface30.opacity(0.88)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [Color.white.opacity(0.20), Color.white.opacity(0.05)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 0.9
                                    )
                            )
                    )
            }
            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
            .accessibilityLabel("Angka \(key)")
        }
    }

    private func runBiometricAuth() async {
        guard !isEvaluatingBiometrics else { return }
        isEvaluatingBiometrics = true
        let result = await KeychainSecurityService.shared.authenticateBiometrics()
        isEvaluatingBiometrics = false

        switch result {
        case .authenticated:
            Haptics.success()
            onUnlock()
        case .fallbackToPin(let reason):
            statusHint = reason
            Haptics.light()
            withAnimation(LivingMotion.liquid) {
                stage = .pin
            }
        case .unavailable:
            withAnimation(LivingMotion.liquid) {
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
        let steps: [CGFloat] = [-12, 12, -9, 9, -5, 5, 0]
        Task {
            for offset in steps {
                withAnimation(.linear(duration: 0.05)) {
                    shakeOffset = offset
                }
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            try? await Task.sleep(nanoseconds: 170_000_000)
            isErrorShaking = false
            enteredPin = ""
        }
    }
}

import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var faceIDEnabled = KeychainSecurityService.shared.faceIDEnabled
    @State private var showChangePinSheet = false
    @State private var copiedBot = false

    private var palette: ThemePalette { appState.palette }

    var body: some View {
        @Bindable var bindable = appState
        let biometric = KeychainSecurityService.shared.availableBiometricKind()

        NavigationStack {
            ZStack {
                NoirAmbientBackdrop(palette: palette)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        // 0. Studio Identity Hero Card
                        identityHeroCard
                            .staggeredEntrance(index: 0)

                        // 1. Theme 60-30-10 Picker
                        themePickerSection
                            .staggeredEntrance(index: 1)

                        // 2. Security: Face ID & Customizable PIN
                        securitySection(biometric: biometric)
                            .staggeredEntrance(index: 2)

                        // 3. Google Docs Integration
                        googleDocsSection(bindable: bindable)
                            .staggeredEntrance(index: 3)

                        // 4. Student Profile & Watermark Note
                        profileSection(bindable: bindable)
                            .staggeredEntrance(index: 4)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 32)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Pengaturan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Haptics.light()
                        dismiss()
                    } label: {
                        Text("Selesai")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.accentForeground)
                            .padding(.horizontal, 14)
                            .frame(height: 32)
                            .background(Capsule().fill(palette.accent10))
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.94))
                }
            }
            .sheet(isPresented: $showChangePinSheet) {
                ChangePinSheet(palette: palette) {
                    appState.showToast(.success, "PIN aplikasi berhasil diperbarui di Keychain")
                }
            }
        }
        .preferredColorScheme(appState.themeID.colorScheme)
    }

    // MARK: - 0. Studio Identity Hero

    private var identityHeroCard: some View {
        HStack(spacing: 14) {
            SholatCamLogoView(palette: palette, size: 54)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("SholatCam")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)

                    Text(appState.themeID.label)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.accent10)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(palette.accentSoft)
                                .overlay(Capsule().strokeBorder(palette.accent10.opacity(0.35), lineWidth: 0.8))
                        )
                        .lineLimit(1)
                }

                let cleanName = appState.profile.namaSiswa.trimmingCharacters(in: .whitespacesAndNewlines)
                let cleanKelas = appState.profile.kelas.trimmingCharacters(in: .whitespacesAndNewlines)
                Text(
                    cleanName.isEmpty
                        ? "Lengkapi profil siswa & tautan Google Docs"
                        : "\(cleanName)\(cleanKelas.isEmpty ? "" : " · \(cleanKelas)")"
                )
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .noirGlassCard(palette: palette, cornerRadius: 24, tintAccent: true, elevated: true)
    }

    // MARK: - 1. Theme 60-30-10 Picker

    private var themePickerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "Tema 60 · 30 · 10", icon: "paintpalette.fill")

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(AppThemeID.allCases) { theme in
                    let active = appState.themeID == theme
                    let p = theme.palette

                    Button {
                        Haptics.selection()
                        withAnimation(LivingMotion.liquid) {
                            appState.themeID = theme
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                GeometryReader { geo in
                                    HStack(spacing: 0) {
                                        p.base60.frame(width: geo.size.width * 0.60)
                                        p.surface30.frame(width: geo.size.width * 0.30)
                                        p.accent10.frame(width: geo.size.width * 0.10)
                                    }
                                }
                                .frame(height: 12)
                                .clipShape(Capsule())
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.20), lineWidth: 0.9))

                                if active {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(palette.accent10)
                                        .symbolEffect(.bounce, value: active)
                                }
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(theme.label)
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(1)
                                Text(theme.subtitle)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(palette.textMuted)
                                    .lineLimit(2)
                            }
                        }
                        .padding(13)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .noirGlassCard(palette: palette, cornerRadius: 20, tintAccent: active, elevated: active)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(active ? palette.accent10 : Color.clear, lineWidth: 1.6)
                        )
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.96))
                }
            }
        }
    }

    // MARK: - 2. Security

    private func securitySection(biometric: KeychainSecurityService.BiometricKind) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "Keamanan (Face ID & PIN)", icon: "lock.shield.fill")

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image(systemName: biometric == .none ? "faceid" : biometric.systemImage)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(palette.accent10)
                        .frame(width: 36, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(palette.accentSoft)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(palette.accent10.opacity(0.32), lineWidth: 0.8)
                                )
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Utamakan \(biometric == .none ? "Face ID" : biometric.displayName)")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                        Text("Otomatis memindai biometrik dulu, lalu geser ke PIN jika gagal.")
                            .font(.system(size: 11))
                            .foregroundStyle(palette.textMuted)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { faceIDEnabled },
                        set: { val in
                            Haptics.selection()
                            faceIDEnabled = val
                            KeychainSecurityService.shared.faceIDEnabled = val
                        }
                    ))
                    .labelsHidden()
                    .tint(palette.success)
                }
                .padding(14)

                Rectangle().fill(palette.separator).frame(height: 0.8).padding(.horizontal, 14)

                Button {
                    Haptics.light()
                    showChangePinSheet = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "key.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                            .frame(width: 36, height: 36)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(palette.fill))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Ubah PIN Aplikasi")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                            Text("Disimpan aman di Keychain iOS (default: 10101)")
                                .font(.system(size: 11))
                                .foregroundStyle(palette.textMuted)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(palette.textMuted)
                    }
                    .padding(14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.98))

                Rectangle().fill(palette.separator).frame(height: 0.8).padding(.horizontal, 14)

                Button {
                    Haptics.medium()
                    appState.lockNow()
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("Kunci Aplikasi Sekarang")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(palette.accent10)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.97))
            }
            .noirGlassCard(palette: palette, cornerRadius: 24)
        }
    }

    // MARK: - 3. Google Docs

    private func googleDocsSection(bindable: Bindable<AppState>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionHeader(title: "Integrasi Google Docs", icon: "doc.text.fill")
                Spacer()
                if let url = appState.googleDocsURL {
                    Button {
                        Haptics.light()
                        openURL(url)
                    } label: {
                        Label("Buka Docs", systemImage: "arrow.up.right")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(palette.accent10)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(
                                Capsule()
                                    .fill(palette.accentSoft)
                                    .overlay(Capsule().strokeBorder(palette.accent10.opacity(0.35), lineWidth: 0.8))
                            )
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.95))
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ID atau Link Google Docs Jurnal")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)

                    TextField("https://docs.google.com/document/d/...", text: bindable.googleDocsID)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(palette.textPrimary)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(palette.base60.opacity(0.85))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 0.9)
                                )
                        )

                    if !appState.cleanDocsID.isEmpty {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(palette.success)
                                .frame(width: 6, height: 6)
                            Text("ID Aktif: \(appState.cleanDocsID)")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(palette.success)
                                .lineLimit(1)
                        }
                    }
                }

                Rectangle().fill(palette.separator).frame(height: 0.8)

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Email Bot (Share sebagai Editor)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                        Text(AppConstants.serviceAccountEmail)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        UIPasteboard.general.string = AppConstants.serviceAccountEmail
                        Haptics.success()
                        withAnimation(LivingMotion.snap) { copiedBot = true }
                        Task {
                            try? await Task.sleep(nanoseconds: 2_000_000_000)
                            withAnimation(LivingMotion.snap) { copiedBot = false }
                        }
                    } label: {
                        Label(copiedBot ? "Tersalin" : "Salin", systemImage: copiedBot ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(copiedBot ? palette.success : palette.textPrimary)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .background(
                                Capsule()
                                    .fill(copiedBot ? palette.successSoft : palette.fill)
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(copiedBot ? palette.success.opacity(0.45) : palette.borderSubtle, lineWidth: 0.9)
                                    )
                            )
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.95))
                }
            }
            .padding(16)
            .noirGlassCard(palette: palette, cornerRadius: 24)
        }
    }

    // MARK: - 4. Student Profile & Watermark

    private func profileSection(bindable: Bindable<AppState>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "Profil & Watermark Kamera", icon: "person.fill")

            VStack(spacing: 12) {
                TextField("Nama Lengkap Siswa", text: bindable.profile.namaSiswa)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(palette.base60.opacity(0.85))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(palette.borderSubtle, lineWidth: 0.9)
                            )
                    )

                HStack(spacing: 10) {
                    Menu {
                        ForEach(StudentProfile.kelasOptions, id: \.self) { k in
                            Button(k) {
                                Haptics.selection()
                                appState.profile.kelas = k
                            }
                        }
                    } label: {
                        HStack {
                            Text(appState.profile.kelas.isEmpty ? "Pilih Kelas" : appState.profile.kelas)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.accent10)
                        }
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(palette.base60.opacity(0.85))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 0.9)
                                )
                        )
                    }

                    Menu {
                        ForEach(StudentProfile.jenisKelaminOptions, id: \.self) { jk in
                            Button(jk) {
                                Haptics.selection()
                                appState.profile.jenisKelamin = jk
                            }
                        }
                    } label: {
                        HStack {
                            Text(appState.profile.jenisKelamin.isEmpty ? "Gender" : appState.profile.jenisKelamin)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.accent10)
                        }
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(palette.base60.opacity(0.85))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 0.9)
                                )
                        )
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Teks Note Watermark Kamera")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)

                    TextField("Captured by GPS Map Camera", text: bindable.profile.customNote)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(palette.base60.opacity(0.85))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 0.9)
                                )
                        )
                }
            }
            .padding(16)
            .noirGlassCard(palette: palette, cornerRadius: 24)
        }
    }

    private func sectionHeader(title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(size: 12.5, weight: .bold, design: .rounded))
            .foregroundStyle(palette.textSecondary)
            .padding(.horizontal, 6)
    }
}

private struct ChangePinSheet: View {
    let palette: ThemePalette
    let onSuccess: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var currentPin = ""
    @State private var newPin = ""
    @State private var confirmPin = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                NoirAmbientBackdrop(palette: palette)

                ScrollView {
                    VStack(spacing: 16) {
                        Text("Masukkan PIN lama, lalu atur PIN baru (4–6 digit angka).")
                            .font(.system(size: 13))
                            .foregroundStyle(palette.textMuted)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(spacing: 12) {
                            pinField(title: "PIN Lama", text: $currentPin, placeholder: "Contoh: 10101")
                            pinField(title: "PIN Baru (4–6 digit)", text: $newPin, placeholder: "Masukkan PIN baru")
                            pinField(title: "Konfirmasi PIN Baru", text: $confirmPin, placeholder: "Ulangi PIN baru")
                        }
                        .padding(16)
                        .noirGlassCard(palette: palette, cornerRadius: 22)

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(palette.danger)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.dangerSoft))
                        }

                        Button {
                            saveNewPin()
                        } label: {
                            Text("Simpan PIN Baru")
                                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.accentForeground)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 50)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(palette.accent10)
                                )
                                .shadow(color: palette.accent10.opacity(0.32), radius: 12, y: 4)
                        }
                        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.97))
                        .padding(.top, 4)
                    }
                    .padding(20)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Ubah PIN")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .presentationDetents([.large])
    }

    private func pinField(title: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textSecondary)

            SecureField(placeholder, text: text)
                .keyboardType(.numberPad)
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(palette.base60.opacity(0.85))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(palette.borderSubtle, lineWidth: 0.9)
                        )
                )
        }
    }

    private func saveNewPin() {
        let result = KeychainSecurityService.shared.changePin(
            current: currentPin.trimmingCharacters(in: .whitespacesAndNewlines),
            newPin: newPin.trimmingCharacters(in: .whitespacesAndNewlines),
            confirmPin: confirmPin.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        if result == .valid {
            Haptics.success()
            onSuccess()
            dismiss()
        } else {
            Haptics.error()
            withAnimation(LivingMotion.snap) {
                errorMessage = result.message
            }
        }
    }
}

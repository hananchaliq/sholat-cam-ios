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
            ScrollView {
                VStack(spacing: 22) {
                    // 1. Theme 60-30-10 Picker
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Tema 60 · 30 · 10", systemImage: "paintpalette.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(palette.textMuted)
                            Spacer()
                        }
                        .padding(.horizontal, 6)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(AppThemeID.allCases) { theme in
                                let active = appState.themeID == theme
                                let p = theme.palette

                                Button {
                                    Haptics.selection()
                                    withAnimation(.easeInOut(duration: 0.22)) {
                                        appState.themeID = theme
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack(spacing: 8) {
                                            // Proportional 60% / 30% / 10% Color Strip
                                            GeometryReader { geo in
                                                HStack(spacing: 0) {
                                                    p.base60.frame(width: geo.size.width * 0.60)
                                                    p.surface30.frame(width: geo.size.width * 0.30)
                                                    p.accent10.frame(width: geo.size.width * 0.10)
                                                }
                                            }
                                            .frame(height: 12)
                                            .clipShape(Capsule())
                                            .overlay(Capsule().strokeBorder(palette.borderStrong, lineWidth: 1))

                                            if active {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.system(size: 16))
                                                    .foregroundStyle(palette.accent10)
                                            }
                                        }

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(theme.label)
                                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                                .foregroundStyle(palette.textPrimary)
                                            Text(theme.subtitle)
                                                .font(.system(size: 10.5))
                                                .foregroundStyle(palette.textMuted)
                                                .lineLimit(2)
                                        }
                                    }
                                    .padding(13)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .fill(palette.surface30)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                    .strokeBorder(
                                                        active ? palette.accent10 : palette.borderSubtle,
                                                        lineWidth: active ? 2 : 1
                                                    )
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // 2. Security: Face ID & Customizable PIN
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Keamanan (Face ID & PIN)", systemImage: "lock.shield.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.textMuted)
                            .padding(.horizontal, 6)

                        VStack(spacing: 0) {
                            HStack(spacing: 12) {
                                Image(systemName: biometric == .none ? "faceid" : biometric.systemImage)
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(palette.accent10)
                                    .frame(width: 34, height: 34)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(palette.accentSoft))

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

                            Rectangle().fill(palette.separator).frame(height: 1)

                            Button {
                                Haptics.light()
                                showChangePinSheet = true
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "key.fill")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(palette.textSecondary)
                                        .frame(width: 34, height: 34)
                                        .background(RoundedRectangle(cornerRadius: 10).fill(palette.fill))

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
                            .buttonStyle(.plain)

                            Rectangle().fill(palette.separator).frame(height: 1)

                            Button {
                                appState.lockNow()
                            } label: {
                                HStack {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 13, weight: .bold))
                                    Text("Kunci Aplikasi Sekarang")
                                        .font(.system(size: 13, weight: .bold))
                                }
                                .foregroundStyle(palette.accent10)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 46)
                            }
                            .buttonStyle(.plain)
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(palette.surface30)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                )
                        )
                    }

                    // 3. Google Docs Integration
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Integrasi Google Docs", systemImage: "doc.text.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(palette.textMuted)
                            Spacer()
                            if let url = appState.googleDocsURL {
                                Button {
                                    openURL(url)
                                } label: {
                                    Label("Buka Docs", systemImage: "arrow.up.right")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(palette.accent10)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 6)

                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("ID atau Link Google Docs Jurnal")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                TextField("https://docs.google.com/document/d/...", text: $bindable.googleDocsID)
                                    .font(.system(size: 12.5, design: .monospaced))
                                    .foregroundStyle(palette.textPrimary)
                                    .autocorrectionDisabled()
                                    .textInputAutocapitalization(.never)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 44)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(palette.base60))

                                if !appState.cleanDocsID.isEmpty {
                                    Text("ID Aktif: \(appState.cleanDocsID)")
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                        .foregroundStyle(palette.success)
                                        .lineLimit(1)
                                }
                            }

                            Rectangle().fill(palette.separator).frame(height: 1)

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
                                    copiedBot = true
                                    Task {
                                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                                        copiedBot = false
                                    }
                                } label: {
                                    Label(copiedBot ? "Tersalin" : "Salin", systemImage: copiedBot ? "checkmark" : "doc.on.doc")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(copiedBot ? palette.success : palette.textPrimary)
                                        .padding(.horizontal, 12)
                                        .frame(minHeight: 36)
                                        .background(RoundedRectangle(cornerRadius: 10).fill(palette.fill))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(palette.surface30)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                )
                        )
                    }

                    // 4. Student Profile & Watermark Note
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Profil & Watermark Kamera", systemImage: "person.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.textMuted)
                            .padding(.horizontal, 6)

                        VStack(spacing: 12) {
                            TextField("Nama Lengkap Siswa", text: $bindable.profile.namaSiswa)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 44)
                                .background(RoundedRectangle(cornerRadius: 12).fill(palette.base60))

                            HStack(spacing: 10) {
                                Menu {
                                    ForEach(StudentProfile.kelasOptions, id: \.self) { k in
                                        Button(k) { appState.profile.kelas = k }
                                    }
                                } label: {
                                    HStack {
                                        Text(appState.profile.kelas.isEmpty ? "Pilih Kelas" : appState.profile.kelas)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(palette.textPrimary)
                                        Spacer()
                                        Image(systemName: "chevron.up.chevron.down")
                                            .font(.system(size: 11))
                                            .foregroundStyle(palette.textMuted)
                                    }
                                    .padding(.horizontal, 12)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(palette.base60))
                                }

                                Menu {
                                    ForEach(StudentProfile.jenisKelaminOptions, id: \.self) { jk in
                                        Button(jk) { appState.profile.jenisKelamin = jk }
                                    }
                                } label: {
                                    HStack {
                                        Text(appState.profile.jenisKelamin.isEmpty ? "Gender" : appState.profile.jenisKelamin)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(palette.textPrimary)
                                        Spacer()
                                        Image(systemName: "chevron.up.chevron.down")
                                            .font(.system(size: 11))
                                            .foregroundStyle(palette.textMuted)
                                    }
                                    .padding(.horizontal, 12)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(palette.base60))
                                }
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text("Teks Note Watermark Kamera")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                TextField("Captured by GPS Map Camera", text: $bindable.profile.customNote)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(palette.textPrimary)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 44)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(palette.base60))
                            }
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(palette.surface30)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                )
                        )
                    }
                }
                .padding(16)
            }
            .background(palette.base60.ignoresSafeArea())
            .navigationTitle("Pengaturan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Selesai") {
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(palette.accent10)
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

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(palette.dangerSoft))
                    }

                    Button {
                        saveNewPin()
                    } label: {
                        Text("Simpan PIN Baru")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(palette.accentForeground)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 50)
                            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(palette.accent10))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(palette.base60.ignoresSafeArea())
            .navigationTitle("Ubah PIN")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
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
                        .fill(palette.surface30)
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(palette.borderSubtle, lineWidth: 1)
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
            errorMessage = result.message
        }
    }
}

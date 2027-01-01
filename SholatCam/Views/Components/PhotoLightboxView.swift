import SwiftUI
import UIKit

struct PhotoLightboxView: View {
    let imageData: Data
    let caption: String
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let uiImage = UIImage(data: imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                scale = max(1.0, min(4.0, lastScale * value.magnification))
                            }
                            .onEnded { _ in
                                lastScale = scale
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(LivingMotion.liquid) {
                            scale = scale > 1.2 ? 1.0 : 2.5
                            lastScale = scale
                        }
                    }
                    .padding()
            }

            VStack {
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color(hex: 0xFACC15))
                            .frame(width: 7, height: 7)
                        Text(caption)
                            .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.94))
                            .lineLimit(1)
                        if scale > 1.05 {
                            Text(String(format: "%.1fx", scale))
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(Color(hex: 0xFACC15))
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.55))
                            .background(NoirGlassBackdropView(isDark: true, style: .systemUltraThinMaterialDark).clipShape(Capsule()))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.9))
                    )

                    Spacer()

                    Button {
                        Haptics.light()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(
                                Circle()
                                    .fill(Color.black.opacity(0.55))
                                    .background(NoirGlassBackdropView(isDark: true, style: .systemUltraThinMaterialDark).clipShape(Circle()))
                                    .overlay(Circle().strokeBorder(Color.white.opacity(0.20), lineWidth: 0.9))
                            )
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.90))
                    .accessibilityLabel("Tutup pratinjau")
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)

                Spacer()
            }
        }
    }
}

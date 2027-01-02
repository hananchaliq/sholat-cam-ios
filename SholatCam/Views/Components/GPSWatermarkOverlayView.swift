import SwiftUI

struct GPSWatermarkOverlayView: View {
    let location: LocationInfo?
    let timestampText: String
    let note: String
    var mapImage: UIImage? = nil
    var containerWidth: CGFloat = 350

    private var scale: CGFloat {
        max(0.65, containerWidth / 345.0)
    }

    private var safeNote: String {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "Captured by GPS Map Hanan" {
            return "Captured by GPS Map Camera"
        }
        return trimmed
    }

    private var regionDisplay: String {
        guard let title = location?.regionTitle, !title.isEmpty else {
            return "Menunggu lokasi GPS..."
        }
        return title.contains("🇮🇩") ? title : "\(title) 🇮🇩"
    }

    var body: some View {
        let pad = round(containerWidth * 0.024)
        let contentW = max(120, containerWidth - pad * 2)
        let mapW = round(contentW * 0.245)
        let mapH = round(contentW * 0.305)
        let cardColor = Color(red: 28.0 / 255.0, green: 22.0 / 255.0, blue: 18.0 / 255.0, opacity: 0.78)
        let tile = location.map { LocationService.latLngToTile(latitude: $0.latitude, longitude: $0.longitude) }

        HStack(alignment: .bottom, spacing: round(pad * 0.6)) {
            // Satellite Mini-Map (matches Web watermarkRenderer.ts 1:1)
            ZStack {
                if let mapImage {
                    Image(uiImage: mapImage)
                        .resizable()
                        .scaledToFill()
                } else if let tileURL = tile?.tileURL {
                    AsyncImage(url: tileURL) { phase in
                        if let img = phase.image {
                            img.resizable().scaledToFill()
                        } else {
                            Color(hex: 0x141A26)
                        }
                    }
                } else {
                    Color(hex: 0x141A26)
                }

                TeardropPinShape()
                    .fill(Color(red: 239.0 / 255.0, green: 68.0 / 255.0, blue: 68.0 / 255.0))
                    .overlay(TeardropPinShape().stroke(Color.white, lineWidth: max(1.0, 1.5 * scale)))
                    .overlay(
                        Circle()
                            .fill(Color(red: 127.0 / 255.0, green: 29.0 / 255.0, blue: 29.0 / 255.0))
                            .frame(width: 5.5 * scale, height: 5.5 * scale)
                            .offset(y: -4.0 * scale)
                    )
                    .frame(width: 17.0 * scale, height: 23.0 * scale)
                    .offset(y: -11.5 * scale)
                    .shadow(color: .black.opacity(0.45), radius: 2.0 * scale, y: 1.0 * scale)
            }
            .frame(width: mapW, height: mapH)
            .clipShape(RoundedRectangle(cornerRadius: round(pad * 0.72), style: .continuous))

            // Unified Folder-Tab Right Card
            VStack(alignment: .trailing, spacing: 0) {
                HStack(spacing: 4.5 * scale) {
                    GpsMapCameraMiniIcon(scale: scale)
                        .frame(width: 13.5 * scale, height: 13.5 * scale)

                    Text("GPS Map Camera")
                        .font(.system(size: 9.5 * scale, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 8.0 * scale)
                .padding(.vertical, 3.0 * scale)
                .background(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 7.5 * scale,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 7.5 * scale,
                        style: .continuous
                    )
                    .fill(cardColor)
                )

                VStack(alignment: .leading, spacing: 1.8 * scale) {
                    Text(regionDisplay)
                        .font(.system(size: 11.2 * scale, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(location?.fullAddress ?? "Aktifkan izin lokasi untuk alamat lengkap")
                        .font(.system(size: 8.6 * scale))
                        .foregroundStyle(.white.opacity(0.94))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(
                        location.map { String(format: "Lat %.6f, Long %.6f", $0.latitude, $0.longitude) }
                            ?? "Lat -, Long -"
                    )
                    .font(.system(size: 8.6 * scale, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.94))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                    Text(timestampText)
                        .font(.system(size: 8.6 * scale, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Text("Note : \(safeNote)")
                        .font(.system(size: 8.6 * scale))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 9.0 * scale)
                .padding(.vertical, 6.0 * scale)
                .shadow(color: .black.opacity(0.75), radius: 1.5 * scale, y: 0.8 * scale)
                .background(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 9.5 * scale,
                        bottomLeadingRadius: 9.5 * scale,
                        bottomTrailingRadius: 9.5 * scale,
                        topTrailingRadius: 0,
                        style: .continuous
                    )
                    .fill(cardColor)
                )
            }
        }
        .frame(width: contentW)
    }

    private struct TeardropPinShape: Shape {
        func path(in rect: CGRect) -> Path {
            let cx = rect.midX
            let r = rect.width * 0.42
            let headY = rect.minY + r + 1
            var path = Path()
            path.move(to: CGPoint(x: cx, y: rect.maxY))
            path.addCurve(
                to: CGPoint(x: cx - r, y: headY),
                control1: CGPoint(x: cx - r * 0.5, y: rect.maxY - rect.height * 0.28),
                control2: CGPoint(x: cx - r, y: headY + r * 0.55)
            )
            path.addArc(
                center: CGPoint(x: cx, y: headY),
                radius: r,
                startAngle: .degrees(180),
                endAngle: .degrees(0),
                clockwise: false
            )
            path.addCurve(
                to: CGPoint(x: cx, y: rect.maxY),
                control1: CGPoint(x: cx + r, y: headY + r * 0.55),
                control2: CGPoint(x: cx + r * 0.5, y: rect.maxY - rect.height * 0.28)
            )
            path.closeSubpath()
            return path
        }
    }

    private struct GpsMapCameraMiniIcon: View {
        let scale: CGFloat

        var body: some View {
            ZStack {
                RoundedRectangle(cornerRadius: 3.5 * scale, style: .continuous)
                    .fill(Color(red: 56.0 / 255.0, green: 189.0 / 255.0, blue: 248.0 / 255.0))
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    HStack(spacing: 0) {
                        Color(red: 74.0 / 255.0, green: 222.0 / 255.0, blue: 128.0 / 255.0)
                        Color(red: 250.0 / 255.0, green: 204.0 / 255.0, blue: 21.0 / 255.0)
                    }
                    .frame(height: 5.8 * scale)
                }
                Circle()
                    .fill(Color(red: 15.0 / 255.0, green: 23.0 / 255.0, blue: 42.0 / 255.0))
                    .frame(width: 8.8 * scale, height: 8.8 * scale)
                    .overlay(
                        Circle().stroke(
                            Color(red: 56.0 / 255.0, green: 189.0 / 255.0, blue: 248.0 / 255.0),
                            lineWidth: max(0.8, 1.0 * scale)
                        )
                    )
                Circle()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: 2.4 * scale, height: 2.4 * scale)
                    .offset(x: -1.0 * scale, y: -1.0 * scale)
            }
            .clipShape(RoundedRectangle(cornerRadius: 3.5 * scale, style: .continuous))
        }
    }
}

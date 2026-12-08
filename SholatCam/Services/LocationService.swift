import CoreLocation
import Foundation
import Observation

struct SatelliteTileCoords: Sendable {
    let x: Int
    let y: Int
    let zoom: Int
    let offsetX: Double
    let offsetY: Double

    var tileURL: URL? {
        URL(string: "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/\(zoom)/\(y)/\(x)")
    }
}

@Observable
@MainActor
final class LocationService: NSObject, CLLocationManagerDelegate {
    private(set) var locationInfo: LocationInfo?
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    private let manager = CLLocationManager()
    private var geocodeCache: [String: LocationInfo] = [:]

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func requestLocation() {
        isLoading = true
        errorMessage = nil

        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            isLoading = false
            errorMessage = "Izin lokasi dinonaktifkan di Pengaturan iPhone."
        @unknown default:
            isLoading = false
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            switch status {
            case .authorizedWhenInUse, .authorizedAlways:
                self.manager.requestLocation()
            case .denied, .restricted:
                self.isLoading = false
                self.errorMessage = "Izin lokasi dinonaktifkan di Pengaturan iPhone."
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in
            await self.handleLocationUpdate(loc)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.isLoading = false
            self.errorMessage = "Mengunci GPS belum berhasil. Ketuk untuk coba lagi."
        }
    }

    private func handleLocationUpdate(_ location: CLLocation) async {
        let lat = location.coordinate.latitude
        let lng = location.coordinate.longitude
        let acc = location.horizontalAccuracy >= 0 ? location.horizontalAccuracy : nil

        if locationInfo == nil {
            locationInfo = LocationInfo(
                latitude: lat,
                longitude: lng,
                accuracy: acc,
                regionTitle: "Indonesia",
                fullAddress: String(format: "Lat %.5f, Long %.5f", lat, lng)
            )
        }

        let resolved = await reverseGeocode(latitude: lat, longitude: lng, accuracy: acc)
        locationInfo = resolved
        isLoading = false
        errorMessage = nil
    }

    func reverseGeocode(latitude: Double, longitude: Double, accuracy: Double? = nil) async -> LocationInfo {
        let cacheKey = String(format: "%.3f,%.3f", latitude, longitude)
        if let cached = geocodeCache[cacheKey] {
            return LocationInfo(
                latitude: latitude,
                longitude: longitude,
                accuracy: accuracy ?? cached.accuracy,
                regionTitle: cached.regionTitle,
                fullAddress: cached.fullAddress
            )
        }

        let clLoc = CLLocation(latitude: latitude, longitude: longitude)
        // Per-call CLGeocoder avoids concurrent cancelation errors during batch imports
        let geocoder = CLGeocoder()
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(clLoc, preferredLocale: Locale(identifier: "id_ID"))
            if let p = placemarks.first {
                let city = p.subAdministrativeArea ?? p.locality ?? p.administrativeArea ?? "Lokasi Perangkat"
                let province = p.administrativeArea ?? ""
                let country = p.country ?? "Indonesia"

                let regionParts = [city, province, country].filter { !$0.isEmpty }
                let uniqueRegion = Array(NSOrderedSet(array: regionParts)).compactMap { $0 as? String }
                let regionTitle = uniqueRegion.joined(separator: ", ")

                let addrParts = [
                    p.thoroughfare,
                    p.subLocality,
                    p.locality,
                    p.subAdministrativeArea,
                    p.administrativeArea,
                    p.postalCode,
                    p.country
                ].compactMap { $0 }.filter { !$0.isEmpty }
                let uniqueAddr = Array(NSOrderedSet(array: addrParts)).compactMap { $0 as? String }
                let fullAddress = uniqueAddr.isEmpty
                    ? String(format: "Lat %.6f, Long %.6f", latitude, longitude)
                    : uniqueAddr.joined(separator: ", ")

                let info = LocationInfo(
                    latitude: latitude,
                    longitude: longitude,
                    accuracy: accuracy,
                    regionTitle: regionTitle,
                    fullAddress: fullAddress
                )
                geocodeCache[cacheKey] = info
                return info
            }
        } catch {
            // Fall through to coordinate fallback
        }

        return LocationInfo(
            latitude: latitude,
            longitude: longitude,
            accuracy: accuracy,
            regionTitle: "Lokasi Perangkat, Indonesia",
            fullAddress: String(format: "Lat %.6f, Long %.6f", latitude, longitude)
        )
    }

    nonisolated static func latLngToTile(latitude: Double, longitude: Double, zoom: Int = 16) -> SatelliteTileCoords {
        let safeLat = latitude.isFinite ? min(85.0511, max(-85.0511, latitude)) : -7.766445
        let safeLng = longitude.isFinite ? min(180.0, max(-180.0, longitude)) : 110.4187
        let n = pow(2.0, Double(zoom))
        let xFloat = ((safeLng + 180.0) / 360.0) * n
        let latRad = safeLat * .pi / 180.0
        let yFloat = ((1.0 - log(tan(latRad) + 1.0 / cos(latRad)) / .pi) / 2.0) * n
        let maxIndex = max(0, Int(n) - 1)
        let x = min(maxIndex, max(0, Int(floor(xFloat))))
        let y = min(maxIndex, max(0, Int(floor(yFloat))))
        return SatelliteTileCoords(
            x: x,
            y: y,
            zoom: zoom,
            offsetX: xFloat - Double(x),
            offsetY: yFloat - Double(y)
        )
    }
}

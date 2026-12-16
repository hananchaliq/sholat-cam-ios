import CoreLocation
import Foundation
import Observation

@Observable
@MainActor
final class QiblaHeadingService: NSObject, CLLocationManagerDelegate {
    private(set) var headingDegrees: Double = 0
    private(set) var sensorActive = false
    private(set) var latitude: Double = -8.8432
    private(set) var longitude: Double = 121.6623
    private(set) var hasGPSFix = false

    private let manager = CLLocationManager()
    private var isActive = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.headingFilter = 1.0
    }

    func start() {
        isActive = true
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            break
        }

        if CLLocationManager.headingAvailable() {
            manager.startUpdatingHeading()
        }
    }

    func stop() {
        isActive = false
        manager.stopUpdatingHeading()
        manager.stopUpdatingLocation()
    }

    func refreshGPS() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self, self.isActive else { return }
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.manager.requestLocation()
                if CLLocationManager.headingAvailable() {
                    self.manager.startUpdatingHeading()
                }
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard newHeading.headingAccuracy >= 0 else { return }
        let resolved = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        Task { @MainActor [weak self] in
            guard let self, self.isActive, resolved.isFinite else { return }
            let normalized = resolved.truncatingRemainder(dividingBy: 360.0)
            self.headingDegrees = normalized < 0 ? normalized + 360.0 : normalized
            self.sensorActive = true
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        let lat = loc.coordinate.latitude
        let lng = loc.coordinate.longitude
        guard lat.isFinite && lng.isFinite else { return }
        Task { @MainActor [weak self] in
            guard let self, self.isActive else { return }
            self.latitude = lat
            self.longitude = lng
            self.hasGPSFix = true
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Keep last valid / default Ende NTT coordinates smoothly
    }
}

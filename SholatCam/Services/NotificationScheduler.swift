import Foundation
import UserNotifications

enum NotificationScheduler {
    private static let idPrefix = "sholatcam.adzan."

    static var localZoneLabel: String {
        let offsetHours = TimeZone.current.secondsFromGMT() / 3600
        switch offsetHours {
        case 7: return "WIB"
        case 8: return "WITA"
        case 9: return "WIT"
        default: return "Lokal"
        }
    }

    static func scheduleDailyAdzanNotifications(times: DailyPrayerTimes) async -> (Bool, String) {
        let center = UNUserNotificationCenter.current()
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            guard granted else {
                return (false, "Izin notifikasi ditolak di Pengaturan iPhone.")
            }

            let pending = await center.pendingNotificationRequests()
            let existingIDs = pending
                .map(\.identifier)
                .filter { $0.hasPrefix(idPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: existingIDs)

            let zone = localZoneLabel
            let schedule: [(PrayerType, String)] = [
                (.subuh, times.subuh),
                (.dzuhur, times.dzuhur),
                (.ashar, times.ashar),
                (.maghrib, times.maghrib),
                (.isya, times.isya)
            ]

            var scheduledCount = 0
            for (prayer, hhmm) in schedule {
                let parts = hhmm.split(separator: ":")
                guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else {
                    continue
                }

                let content = UNMutableNotificationContent()
                content.title = "Waktu Sholat \(prayer.displayLabel)"
                content.body = "Saatnya sholat \(prayer.displayLabel) (\(hhmm) \(zone)). Buka SholatCam untuk dokumentasi ke Google Docs."
                content.sound = .default

                var comps = DateComponents()
                comps.hour = hour
                comps.minute = minute

                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
                let req = UNNotificationRequest(
                    identifier: "\(idPrefix)\(prayer.rawValue)",
                    content: content,
                    trigger: trigger
                )
                try await center.add(req)
                scheduledCount += 1
            }

            return (true, "\(scheduledCount) pengingat adzan lokal iOS aktif di layar kunci.")
        } catch {
            return (false, "Gagal menjadwalkan notifikasi: \(error.localizedDescription)")
        }
    }
}

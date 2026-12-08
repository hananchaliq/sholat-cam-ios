import Foundation

struct CameraClockState: Equatable, Sendable {
    /// Default true: follows device/iPhone clock in real time
    let syncToPhone: Bool
    /// Offset in seconds added to real wall-clock `now` when `syncToPhone == false`
    let offsetSeconds: TimeInterval

    static let `default` = CameraClockState(syncToPhone: true, offsetSeconds: 0)
}

enum CameraClock {
    static func effectiveTime(now: Date, state: CameraClockState) -> Date {
        if state.syncToPhone {
            return now
        }
        return now.addingTimeInterval(state.offsetSeconds)
    }

    static func setSyncToPhone(_ syncToPhone: Bool) -> CameraClockState {
        CameraClockState(syncToPhone: syncToPhone, offsetSeconds: 0)
    }

    static func applyCustomDate(
        now: Date,
        state: CameraClockState,
        dateString: String,
        calendar: Calendar = .current
    ) -> CameraClockState {
        let parts = dateString.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]),
              (1900...2100).contains(year),
              (1...12).contains(month),
              (1...31).contains(day) else {
            return state
        }

        let current = effectiveTime(now: now, state: state)
        let timeComps = calendar.dateComponents([.hour, .minute, .second], from: current)
        var targetComps = DateComponents()
        targetComps.year = year
        targetComps.month = month
        targetComps.day = day
        targetComps.hour = timeComps.hour ?? 0
        targetComps.minute = timeComps.minute ?? 0
        targetComps.second = timeComps.second ?? 0

        guard let target = calendar.date(from: targetComps) else { return state }
        let verified = calendar.dateComponents([.year, .month, .day], from: target)
        guard verified.year == year, verified.month == month, verified.day == day else {
            return state
        }

        return CameraClockState(
            syncToPhone: false,
            offsetSeconds: target.timeIntervalSince(now)
        )
    }

    static func applyCustomTime(
        now: Date,
        state: CameraClockState,
        timeString: String,
        calendar: Calendar = .current
    ) -> CameraClockState {
        let parts = timeString.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":")
        guard parts.count == 2 || parts.count == 3,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]),
              (0...23).contains(hour),
              (0...59).contains(minute) else {
            return state
        }

        let second: Int
        if parts.count == 3 {
            guard let s = Int(parts[2]), (0...59).contains(s) else { return state }
            second = s
        } else {
            second = 0
        }

        let current = effectiveTime(now: now, state: state)
        let dateComps = calendar.dateComponents([.year, .month, .day], from: current)
        var targetComps = DateComponents()
        targetComps.year = dateComps.year
        targetComps.month = dateComps.month
        targetComps.day = dateComps.day
        targetComps.hour = hour
        targetComps.minute = minute
        targetComps.second = second

        guard let target = calendar.date(from: targetComps) else { return state }
        return CameraClockState(
            syncToPhone: false,
            offsetSeconds: target.timeIntervalSince(now)
        )
    }

    static func applyPickedDate(
        now: Date,
        state: CameraClockState,
        pickedDate: Date,
        calendar: Calendar = .current
    ) -> CameraClockState {
        let dateStr = PrayerDetector.formatDateInput(pickedDate, calendar: calendar)
        return applyCustomDate(now: now, state: state, dateString: dateStr, calendar: calendar)
    }

    static func applyPickedTime(
        now: Date,
        state: CameraClockState,
        pickedTime: Date,
        calendar: Calendar = .current
    ) -> CameraClockState {
        let timeStr = PrayerDetector.formatTimeInput(pickedTime, calendar: calendar)
        return applyCustomTime(now: now, state: state, timeString: timeStr, calendar: calendar)
    }

    static func nudge(state: CameraClockState, deltaMinutes: Int) -> CameraClockState {
        let base = state.syncToPhone ? 0 : state.offsetSeconds
        return CameraClockState(
            syncToPhone: false,
            offsetSeconds: base + TimeInterval(deltaMinutes * 60)
        )
    }

    static func formatClockWithSeconds(_ date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.hour, .minute, .second], from: date)
        return String(
            format: "%02d:%02d:%02d",
            comps.hour ?? 0,
            comps.minute ?? 0,
            comps.second ?? 0
        )
    }
}

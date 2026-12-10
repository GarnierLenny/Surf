import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// What Surf and its three Screen Time extensions (the shield's look, its buttons,
/// the monitor) share through the App Group. Nothing here leaves the phone, and
/// Surf never learns which app you guard: Apple only hands over opaque tokens.
nonisolated enum GuardShared {
    static let group = "group.com.garnierlenny.surf"
    /// Continue lets you in for this long, and so does a ride from the shield.
    static let liftMinutes = 15.0
    /// Continue waits this long after the first tap (one breath).
    static let breathSeconds = 5.0
    static var lifting: DeviceActivityName { DeviceActivityName("lift") }

    /// Your face (your piece on your sea), drawn by Surf for the shield's icon.
    static var faceURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appending(path: "face.png")
    }

    private static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }
    private static var store: ManagedSettingsStore { ManagedSettingsStore(named: .init("guard")) }

    /// The apps you guard (Apple's picker result).
    static var selection: FamilyActivitySelection? {
        get { defaults.data(forKey: "selection").flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } }
        set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "selection") }
    }

    static var isOn: Bool {
        get { defaults.bool(forKey: "isOn") }
        set { defaults.set(newValue, forKey: "isOn") }
    }

    /// Your newest note to yourself, shown on the shield.
    static var note: String? {
        get { defaults.string(forKey: "note") }
        set { defaults.set(newValue, forKey: "note") }
    }

    /// The first tap on Continue; the second, a breath later, lets you in.
    static var continueAsked: Date? {
        get { defaults.object(forKey: "continueAsked") as? Date }
        set { defaults.set(newValue, forKey: "continueAsked") }
    }

    /// The app the shield was over when you tapped Ride: the lift after the dive is for it alone.
    static var rideApp: ApplicationToken? {
        get { defaults.data(forKey: "rideApp").flatMap { try? JSONDecoder().decode(ApplicationToken.self, from: $0) } }
        set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "rideApp") }
    }

    /// "Ride the wave" was tapped on the shield: Surf opens on a dive.
    static var rideAsked: Date? {
        get { defaults.object(forKey: "rideAsked") as? Date }
        set { defaults.set(newValue, forKey: "rideAsked") }
    }

    /// True while Continue is waiting for its second tap (a stale first tap starts over).
    static var breathing: Bool {
        continueAsked.map { Date().timeIntervalSince($0) < 120 } ?? false
    }

    /// Shield what you guard, or nothing when the Guard is off.
    static func apply() {
        let s = store
        guard isOn, let sel = selection, !sel.applicationTokens.isEmpty else {
            s.clearAllSettings()
            return
        }
        s.shield.applications = sel.applicationTokens
    }

    /// Lets you into `app` for 15 minutes (nil: everything guarded); the monitor shields it all
    /// again when the time is up. Your other guarded app keeps its shield.
    /// ponytail: one shared timer, so a second lift also stretches the first one; per-app timers if that matters.
    static func lift(_ app: ApplicationToken?) {
        guard isOn else { return }
        let now = Date(), cal = Calendar.current
        let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        // Apple's shortest schedule is 15 minutes, a few seconds over to be safe.
        let schedule = DeviceActivitySchedule(intervalStart: cal.dateComponents(parts, from: now),
                                              intervalEnd: cal.dateComponents(parts, from: now.addingTimeInterval(liftMinutes * 60 + 5)),
                                              repeats: false)
        let center = DeviceActivityCenter()
        center.stopMonitoring([lifting])
        do {
            try center.startMonitoring(lifting, during: schedule)
            let s = store
            if let app, let rest = s.shield.applications?.subtracting([app]), !rest.isEmpty {
                s.shield.applications = rest
            } else {
                s.clearAllSettings()
            }
        } catch {
            apply() // no way to put it back later: keep guarding rather than lift for good
        }
    }
}

import DeviceActivity

/// Puts the shield back when the 15 minutes Continue (or a ride) gave you are up.
final class GuardMonitor: DeviceActivityMonitor {
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        if activity == GuardShared.lifting { GuardShared.apply() }
    }
}

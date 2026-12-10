import ManagedSettings
import UserNotifications

/// The shield's two buttons. Ride the wave opens Surf's dive; Continue asks for one
/// breath, then lets you in for 15 minutes. A pause, never a block.
final class ShieldButtons: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        completionHandler(respond(to: action, app: application))
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        completionHandler(respond(to: action, app: nil))
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        completionHandler(respond(to: action, app: nil))
    }

    /// `app`: the app under the shield, so only it lifts (you guard up to two).
    private func respond(to action: ShieldAction, app: ApplicationToken?) -> ShieldActionResponse {
        switch action {
        case .primaryButtonPressed:
            GuardShared.continueAsked = nil
            GuardShared.rideAsked = Date()
            GuardShared.rideApp = app
            if #available(iOS 26.5, *) { return .openParentalControlsApp }
            // Before iOS 26.5 a shield can't open its app: a notification takes you there.
            let note = UNMutableNotificationContent()
            note.title = "Your wave is here"
            note.body = "Tap to ride it. 90 seconds."
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "ride", content: note, trigger: nil))
            return .close
        case .secondaryButtonPressed:
            if GuardShared.breathing, let asked = GuardShared.continueAsked {
                // A tap before the breath is over keeps the shield; after it, you're in.
                guard Date().timeIntervalSince(asked) >= GuardShared.breathSeconds else { return .defer }
                GuardShared.continueAsked = nil
                GuardShared.lift(app)
                return .none
            }
            GuardShared.continueAsked = Date()
            return .defer // the shield redraws as "Take a breath"
        default:
            return .close
        }
    }
}

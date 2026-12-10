import ManagedSettings
import ManagedSettingsUI
import UIKit

/// How the shield looks. Apple fixes the layout; Surf picks the colours, the icon and
/// the words (canvas row 4): your face, your own note when you wrote one, and
/// Continue named after the app, so it reads as a pause, never a block.
final class ShieldLook: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        shield(application.localizedDisplayName)
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        shield(application.localizedDisplayName)
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        shield(webDomain.domain)
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        shield(webDomain.domain)
    }

    private func shield(_ name: String?) -> ShieldConfiguration {
        let app = name ?? "This app"
        let breath = GuardShared.breathing
        let title = breath ? "Take a breath" : "A wave is rising"
        let sub: String
        if breath {
            sub = "Tap again in 5 seconds and \(app) opens. Or ride the wave instead."
        } else if let note = GuardShared.note, !note.isEmpty {
            sub = "“\(note)”\nFrom the calm you, for right now."
        } else {
            sub = "\(app) can wait 90 seconds. Ride the urge first, then decide."
        }
        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor(red: 6 / 255, green: 22 / 255, blue: 32 / 255, alpha: 0.92),
            icon: icon,
            title: .init(text: title, color: .white),
            subtitle: .init(text: sub, color: UIColor(red: 143 / 255, green: 176 / 255, blue: 198 / 255, alpha: 1)),
            primaryButtonLabel: .init(text: "Ride the wave", color: UIColor(red: 3 / 255, green: 16 / 255, blue: 26 / 255, alpha: 1)),
            primaryButtonBackgroundColor: crest,
            secondaryButtonLabel: .init(text: breath ? "Tap again in 5 seconds" : "Continue to \(app)",
                                        color: UIColor(red: 143 / 255, green: 176 / 255, blue: 198 / 255, alpha: 1)))
    }

    private let crest = UIColor(red: 90 / 255, green: 209 / 255, blue: 230 / 255, alpha: 1)

    /// Your face, the piece you picked on your sea (saved by Surf): the shield speaks for you.
    /// Before your first piece, Surf's own icon.
    private var icon: UIImage? {
        if let url = GuardShared.faceURL, let face = UIImage(contentsOfFile: url.path) { return face }
        guard let surf = UIImage(named: "surf-icon", in: Bundle(for: ShieldLook.self), with: nil) else { return nil }
        let size = surf.size
        return UIGraphicsImageRenderer(size: size).image { _ in
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.width * 0.2237).addClip()
            surf.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

import ManagedSettings
import ManagedSettingsUI
import UIKit

/// How the shield looks. Apple fixes the layout; Surf picks the colours, the icon and
/// the words (canvas row 4): a drawn wave, your own note when you wrote one, and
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
            sub = "“\(note)”\nYou wrote this for right now."
        } else {
            sub = "\(app) can wait 90 seconds. Ride the urge first, then decide."
        }
        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor(red: 6 / 255, green: 22 / 255, blue: 32 / 255, alpha: 0.92),
            icon: wave,
            title: .init(text: title, color: .white),
            subtitle: .init(text: sub, color: UIColor(red: 143 / 255, green: 176 / 255, blue: 198 / 255, alpha: 1)),
            primaryButtonLabel: .init(text: "Ride the wave", color: UIColor(red: 3 / 255, green: 16 / 255, blue: 26 / 255, alpha: 1)),
            primaryButtonBackgroundColor: crest,
            secondaryButtonLabel: .init(text: breath ? "Tap again in 5 seconds" : "Continue to \(app)",
                                        color: UIColor(red: 143 / 255, green: 176 / 255, blue: 198 / 255, alpha: 1)))
    }

    private let crest = UIColor(red: 90 / 255, green: 209 / 255, blue: 230 / 255, alpha: 1)

    /// A drawn wave instead of the app's icon: two swells in the crest colour.
    private var wave: UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 84, height: 84)).image { _ in
            for (y, alpha) in [(36.0, 1.0), (54.0, 0.55)] {
                let p = UIBezierPath()
                p.move(to: CGPoint(x: 8, y: y))
                p.addCurve(to: CGPoint(x: 42, y: y), controlPoint1: CGPoint(x: 19, y: y - 14), controlPoint2: CGPoint(x: 31, y: y - 14))
                p.addCurve(to: CGPoint(x: 76, y: y), controlPoint1: CGPoint(x: 53, y: y + 14), controlPoint2: CGPoint(x: 65, y: y + 14))
                p.lineWidth = 7
                p.lineCapStyle = .round
                crest.withAlphaComponent(alpha).setStroke()
                p.stroke()
            }
        }
    }
}

import Foundation
import Observation
import UserNotifications

// Surf's notifications (10 Dec, with the UI and retention skills): help, never guilt.
// - The check-in: once a day at your hardest time, opt-in. Skipped on a day you already
//   rode; scheduled a week ahead and refreshed when you open Surf, so it goes quiet on its
//   own if you're away. Never names the urge: a lock screen is public.
// - One comeback after a week of silence: nothing reset. Never repeated.
// - The Guard's "Your wave is here" (iOS before 26.5) lives in its extension.
// No recaps, milestones or promos, ever.

enum CheckIns {
    /// When each "hardest time" checks in, in minutes after midnight.
    static func minutes(for bucket: TimeBucket?) -> Int {
        switch bucket {
        case .morning: 8 * 60 + 30
        case .midday: 12 * 60 + 30
        case .late: 22 * 60
        default: 19 * 60 // evening, all day, or not said
        }
    }

    /// Your hardest time, from onboarding: the one each urge lists first (where you left the
    /// sun), most often across urges; a tie goes to the time picked for the most urges.
    static func hardest(_ s: SurfState) -> TimeBucket? {
        let lists = s.urgeTiming.values, firsts = lists.compactMap(\.first), all = lists.flatMap { $0 }
        func score(_ b: TimeBucket) -> (Int, Int) { (firsts.filter { $0 == b }.count, all.filter { $0 == b }.count) }
        return TimeBucket.allCases.max { score($0) < score($1) }.flatMap { b in all.contains(b) ? b : nil }
    }

    /// Every time it hits: the hardest first, then the others in the day's order.
    static func times(_ s: SurfState) -> [TimeBucket] {
        guard let h = hardest(s) else { return [] }
        return [h] + TimeBucket.allCases.filter { b in b != h && b != .allday && s.urgeTiming.values.contains { $0.contains(b) } }
    }

    static func label(_ minutes: Int) -> String {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date())?
            .formatted(date: .omitted, time: .shortened) ?? "\(minutes / 60):\(String(format: "%02d", minutes % 60))"
    }

    private static let lines = [
        "This is often when it rises. If it comes, ride it: Surf is one tap away.",
        "No need to push anything away. If a wave comes, breathe with the sea for 90 seconds.",
        "Checking in. However today went, your reef is still growing.",
        "If the pull is here, let it rise and fall. One tap, 90 seconds.",
        "A wave can't stay up forever. If one is building, ride it here.",
        "Whatever you choose, nothing resets. Surf is here if you want it.",
    ]

    /// Asks iOS once, then turns check-ins on at your hardest time. False when refused.
    static func enable(_ store: Store) async -> Bool {
        let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        guard ok else { return false }
        store.s.checkIn = store.s.checkIn ?? minutes(for: hardest(store.s))
        await refresh(store.s)
        return true
    }

    /// Re-plans the next seven check-ins and the comeback from now.
    static func refresh(_ s: SurfState) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { $0.hasPrefix("checkin") || $0 == "comeback" })
        guard let at = s.checkIn, await center.notificationSettings().authorizationStatus == .authorized else { return }

        let cal = Calendar.current, now = Date()
        let rodeToday = s.entries.contains { cal.isDateInToday(Date(timeIntervalSince1970: $0.timestamp / 1000)) }
        let note = s.futureNotes.first?.text
        for day in 0..<7 {
            guard let base = cal.date(byAdding: .day, value: day, to: now),
                  let when = cal.date(bySettingHour: at / 60, minute: at % 60, second: 0, of: base),
                  when > now, !(day == 0 && rodeToday) else { continue }
            let c = UNMutableNotificationContent()
            let n = cal.ordinality(of: .day, in: .era, for: when) ?? day
            if let note, n % 7 == 3 {
                c.title = "A note from you"
                c.body = "“\(note)”"
            } else {
                c.title = "A gentle check-in"
                c.body = lines[n % lines.count]
            }
            c.userInfo = ["ride": true]
            let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: when)
            try? await center.add(UNNotificationRequest(identifier: "checkin-\(day)", content: c,
                                                        trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
        // Away a whole week: one quiet word, then nothing until you're back.
        guard let back = cal.date(byAdding: .day, value: 7, to: now),
              let when = cal.date(bySettingHour: at / 60, minute: at % 60, second: 0, of: back) else { return }
        let c = UNMutableNotificationContent()
        c.title = "Your reef is just as you left it"
        c.body = "Nothing reset, nothing lost. A wave is one tap away whenever you want one."
        try? await center.add(UNNotificationRequest(identifier: "comeback", content: c,
                                                    trigger: UNCalendarNotificationTrigger(dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: when), repeats: false)))
    }
}

/// Opens the dive when you tap a check-in. Surf open already: no banner, you're here.
@Observable
final class Notices: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notices()
    /// Bumped by each tap on a check-in; the root view starts a dive.
    var rides = 0

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let ride = response.notification.request.content.userInfo["ride"] as? Bool == true
        completionHandler()
        if ride { Task { @MainActor in Notices.shared.rides += 1 } }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([])
    }
}

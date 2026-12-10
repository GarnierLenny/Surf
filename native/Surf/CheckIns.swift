import Foundation
import Observation
import UserNotifications

// Surf's notifications (10 Dec, with the UI and retention skills): help, never guilt.
// - The check-in: at your hardest time (or the times you tick), opt-in. Skipped on a day you already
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

    /// Your hardest time, from onboarding: the one each urge lists first (your first pick), most
    /// often across urges; a tie goes to the time picked for the most urges.
    static func hardest(_ s: SurfState) -> TimeBucket? {
        let lists = s.urgeTiming.values, firsts = lists.compactMap(\.first), all = lists.flatMap { $0 }
        func score(_ b: TimeBucket) -> (Int, Int) { (firsts.filter { $0 == b }.count, all.filter { $0 == b }.count) }
        return TimeBucket.allCases.max { score($0) < score($1) }.flatMap { b in all.contains(b) ? b : nil }
    }

    static func label(_ minutes: Int) -> String {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date())?
            .formatted(date: .omitted, time: .shortened) ?? "\(minutes / 60):\(String(format: "%02d", minutes % 60))"
    }

    private static let lines = [
        "This is often when it rises. If it comes, ride it: Surf is one tap away. 🏄",
        "No need to push anything away. If a wave comes, breathe with the sea for 90 seconds. 🌬️",
        "Checking in. However today went, your reef is still growing. 🪸",
        "If the pull is here, let it rise and fall. One tap, 90 seconds. 🫧",
        "A wave can't stay up forever. If one is building, ride it here. ⏳",
        "Whatever you choose, nothing resets. Surf is here if you want it. 🐚",
    ]

    /// How you said you feel just before (first run), said back on alternate days. A feeling,
    /// never the urge.
    private static let feelingLines: [String: String] = [
        "Bored": "Bored? 🥱 That’s often when it starts. If the pull comes, ride it here: one tap, 90 seconds.",
        "Stressed": "Stressed? 😮‍💨 Breathe with the sea for 90 seconds before anything else.",
        "Lonely": "Feeling alone? 🫂 That’s often when it rises. Surf is one tap away.",
        "Tired": "Tired? 😴 This is often when the pull is strongest. Ride it here, 90 seconds.",
        "Anxious": "Anxious? 💭 Let it rise and fall with the sea. One tap, 90 seconds.",
        "Restless": "Restless? 🌀 Let the wave pass before you decide. One tap, 90 seconds.",
        "Celebrating": "Celebrating? 🎉 Enjoy it. If a wave comes, Surf is one tap away.",
    ]

    /// The check-in's words on day n: every other day, how you feel just before it hits.
    static func line(for s: SurfState, _ n: Int) -> String {
        let felt = s.feelings.compactMap { feelingLines[$0] }
        guard !felt.isEmpty, n.isMultiple(of: 2) else { return lines[n % lines.count] }
        let line = felt[(n / 2) % felt.count]
        // Your name only comes with something you told Surf: never a bare "Hey Lenny!".
        let name = s.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? line : "\(name), \(line.prefix(1).lowercased())\(line.dropFirst())"
    }

    /// Asks iOS once, then turns check-ins on at `times` (minutes after midnight; by default
    /// your hardest time). False when refused.
    static func enable(_ store: Store, at times: [Int]? = nil) async -> Bool {
        let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        guard ok else { return false }
        store.s.checkIns = times ?? (store.s.checkIns.isEmpty ? [minutes(for: hardest(store.s))] : store.s.checkIns)
        await refresh(store.s)
        return true
    }

    /// Re-plans the next seven days of check-ins and the comeback from now.
    static func refresh(_ s: SurfState) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { $0.hasPrefix("checkin") || $0 == "comeback" })
        let times = s.checkIns.sorted()
        guard let first = times.first, await center.notificationSettings().authorizationStatus == .authorized else { return }

        let cal = Calendar.current, now = Date()
        let rodeToday = s.entries.contains { cal.isDateInToday(Date(timeIntervalSince1970: $0.timestamp / 1000)) }
        let note = s.futureNotes.first?.text
        for day in 0..<7 {
            for (k, at) in times.enumerated() {
                guard let base = cal.date(byAdding: .day, value: day, to: now),
                      let when = cal.date(bySettingHour: at / 60, minute: at % 60, second: 0, of: base),
                      when > now, !(day == 0 && rodeToday) else { continue }
                let c = UNMutableNotificationContent()
                let n = cal.ordinality(of: .day, in: .era, for: when) ?? day
                if let note, n % 7 == 3, k == 0 {
                    c.title = "A note from you 💌"
                    c.body = "“\(note)”"
                } else {
                    c.title = "A gentle check-in 🌊"
                    c.body = line(for: s, n + k)
                }
                c.userInfo = ["ride": true]
                let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: when)
                try? await center.add(UNNotificationRequest(identifier: "checkin-\(day)-\(k)", content: c,
                                                            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
            }
        }
        // Away a whole week: one quiet word, then nothing until you're back.
        guard let back = cal.date(byAdding: .day, value: 7, to: now),
              let when = cal.date(bySettingHour: first / 60, minute: first % 60, second: 0, of: back) else { return }
        let c = UNMutableNotificationContent()
        c.title = "Your reef is just as you left it 🪸"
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

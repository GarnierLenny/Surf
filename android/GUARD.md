# Guard on Android: options and Play policy risk (14 Dec 2026)

## Recommendation

**Use an AccessibilityService, not declared as an accessibility tool, with a prominent in-app disclosure and the Play Accessibility API declaration.** one sec and Opal ship it on Play today [19][22]. It is event-driven, so there is no foreground service and no polling. It can stay close to the iOS privacy story: window-state events only, `canRetrieveWindowContent=false`, `packageNames` set at runtime to the 2 chosen apps (documented fields [7]; untested, inference). The wave can be drawn as a `TYPE_ACCESSIBILITY_OVERLAY` window, which only a connected AccessibilityService may draw [8].

Ship that alone. Add the usage-access fallback (B, one sec's model [20]) only if reviewers or users push back.

## Options

| Option | How it works | Play risk | Setup friction | Reliability |
|---|---|---|---|---|
| **A. AccessibilityService** | The system sends Surf an event when a chosen app's window opens, and Surf shows the wave over it | **Medium.** Allowed for non-tool apps with disclosure, consent, a declaration form and a mention in the listing [1][2]. No Google page names digital wellbeing either way. A reviewer could invoke "use narrower APIs when possible" [2]. Seen rejections cite a missing disclosure [26]. 2025 change: no autonomous actions [3], irrelevant to Surf | One toggle in Accessibility settings, behind Android's warning. A periodic privacy notification for non-tool services [7] | Fast and event-driven. No FGS (inference). OEM battery savers and reboots can switch it off [25][22 reviews]. Revoked when Android 17 Advanced Protection is on (opt-in) [5][6] |
| **B. Usage access + overlay + FGS** | A `specialUse` foreground service polls `UsageStatsManager.queryEvents`, then starts Surf's activity, allowed because the overlay permission exempts it from background-launch limits [9][11] | **Low to medium.** No Play policy or form names `PACKAGE_USAGE_STATS` (none found: inference). `SYSTEM_ALERT_WINDOW` only has to send users to Settings [2]. The `specialUse` FGS needs a declaration with a video and is "subject to review" [12][14] | Two Settings toggles (usage access [10], overlay), notification permission, in practice a battery exemption | Polling lag (~0.8 s, one developer's figure [26]), a permanent notification, killed by the system or OEM [20]. Android 15+: restarting the FGS from the background needs a visible overlay [13] |
| **C. Official blocking API** | None for consumer apps. `setPackagesSuspended` needs device or profile owner [15]. `QUERY_APP_USAGE` is `internal\|role` [10]. Android's built-in parental controls and Family Link are Settings screens behind a PIN, with no third-party API [16] | n/a | n/a | n/a |

**Comparable apps:**
- **one sec:** Accessibility plus overlay, with a usage-access fallback. Its Play listing has an "Accessibility Service API" privacy line [19][20][21].
- **Opal:** AccessibilityService on Android 14+ [22].
- **ScreenZen:** usage access, overlay, accessibility and a battery-saver exemption [24]. Its listing says accessibility is "to block websites" [23].
- **Freedom:** Accessibility; tells users to turn off battery optimisation [25].

## What the Play declaration needs to say (option A)

- **Accessibility API form [1]:** Not an accessibility tool (`isAccessibilityTool` false; only disability-first apps qualify). Purpose: "Detects when the user opens an app they chose in Surf and shows a 90-second breathing screen with a Continue button." Data: only the package name of the foreground window, filtered to the chosen apps. No screen content. Nothing collected or shared, everything processed on the device. No actions performed. It never blocks disabling or uninstalling an app [2]. Attach a video of the disclosure and the feature.
- **In-app disclosure:** A screen of its own, before sending the user to Settings. It is not bundled with other consent, says what is accessed and why, and needs a tap to accept [1].
- **Store listing:** An "AccessibilityService API" paragraph, like one sec's [2][19].
- **Data safety:** On-device processing is not "collected" [17].
- **App picker:** Use a `<queries>` launcher-intent filter, not `QUERY_ALL_PACKAGES` [18]. Unlike iOS, Surf will see package names on the device.
- **If B is added:** The `specialUse` FGS property and its Play Console declaration (description, user impact, video) [12][14].

## Open questions

1. Can an AccessibilityService start Surf's activity from the background without the overlay permission? The current background-start doc doesn't list it [11], and one sec still asks for overlay [21]. Test on Android 14 to 17, or stay with `TYPE_ACCESSIBILITY_OVERLAY`.
2. one sec's listing says it is "covered by U.S. Patent 12,468,828 B2" [19]. Check its claims against Guard's breathing interstitial. This is legal, not Play policy.
3. No 2026 rejection citing the "narrower API" clause for wellbeing apps found; comparable apps updated Nov to Dec 2026 [19][22][23]. The 2027 policy preview doesn't change accessibility [4].
4. Is the Advanced Protection share big enough to justify B? Probably small, since it's opt-in (inference).

## Sources

[1] https://support.google.com/googleplay/android-developer/answer/10964491
[2] https://support.google.com/googleplay/android-developer/answer/16558241
[3] (30 Oct 2025 update: no autonomous actions) https://support.google.com/googleplay/android-developer/answer/16550159
[4] (2027 preview, no accessibility change) https://support.google.com/googleplay/android-developer/answer/16909972
[5] https://blog.google/security/android-advanced-protection-updates/ (1 Oct 2026)
[6] https://www.malwarebytes.com/blog/mobile/2026/03/google-cracks-down-on-android-apps-abusing-accessibility
[7] https://developer.android.com/reference/android/accessibilityservice/AccessibilityServiceInfo
[8] https://developer.android.com/reference/android/view/WindowManager.LayoutParams#TYPE_ACCESSIBILITY_OVERLAY
[9] https://developer.android.com/reference/android/app/usage/UsageStatsManager
[10] https://developer.android.com/reference/android/Manifest.permission
[11] https://developer.android.com/guide/components/activities/background-starts
[12] https://developer.android.com/develop/background-work/services/fgs/service-types
[13] https://developer.android.com/about/versions/15/behavior-changes-15#fgs-sysalert
[14] https://support.google.com/googleplay/android-developer/answer/13392821
[15] https://developer.android.com/reference/android/app/admin/DevicePolicyManager
[16] https://support.google.com/android/answer/16766047
[17] https://support.google.com/googleplay/android-developer/answer/10787469
[18] https://developer.android.com/training/package-visibility/declaring
[19] https://play.google.com/store/apps/details?id=wtf.riedel.onesec
[20] https://tutorials.one-sec.app/en/articles/3148866
[21] https://tutorials.one-sec.app/en/articles/3034754
[22] https://play.google.com/store/apps/details?id=com.withopal.opal
[23] https://play.google.com/store/apps/details?id=com.screenzen
[24] https://www.whistleout.com/CellPhones/Apps/screenzen-app-review (17 Jun 2026)
[25] https://support.freedom.to/en/articles/4523596-android-battery-optimization-settings
[26] https://dev.to/lui61140/why-i-removed-accessibilityservice-from-my-android-app-and-finally-got-into-play-store-4i52

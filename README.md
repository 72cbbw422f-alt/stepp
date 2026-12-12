# STEPPIT

A focused, premium step-counting app for iPhone, with Apple Watch support planned for a later phase.

## Product direction
- **Platform:** iPhone first; Apple Watch companion later.
- **Design:** cinematic dark interface — near-black surfaces, warm amber/orange glow, luminous progress ring, restrained glass-like cards, elegant typography.
- **Primary data source:** Apple Health via HealthKit.
- **Core principle:** fast, glanceable, dependable. No social feed, ads, or unnecessary gamification.

## Version 1 — implemented scope
- Today: step count, configurable daily goal, progress ring, remaining steps, and an estimated end-of-day total based on the current pace.
- Today metrics: walking/running distance, active energy, and exercise minutes.
- Health sync: loading state, last successful refresh time, manual refresh, and an inline error message.
- Week: seven-day step chart and daily totals.
- History: 30 calendar days, daily totals, average steps, best day, goal days, goal completion rate, longest goal streak, and a horizontally scrollable chart.
- Trends: rolling seven-day average, comparison of the latest seven completed days with the previous seven completed days, and weekday averages across the available 30-day window.
- Goals: editable daily step target from 1,000 to 30,000 in 500-step increments, persisted on device.
- Home Screen widget: small and medium WidgetKit variants showing today's steps, goal progress, and remaining steps. The app publishes a snapshot through the shared App Group `group.se.steppit.shared`.
- Accessibility: VoiceOver labels for the main progress ring and metric/stat cards.
- Data interpretation: missing HealthKit buckets are represented as zero recorded steps; this must not be interpreted as proof of inactivity. HealthKit does not disclose read-permission status to the app, so a successful authorization request alone cannot confirm that read access was granted.

## Build and installation
- GitHub Actions builds both the iOS Simulator target and a Release iOS device app.
- The workflow packages the device app as an **unsigned IPA** named `STEPPIT-unsigned.ipa` and uploads it as the `STEPPIT-unsigned-IPA` workflow artifact.
- Download the artifact from the successful GitHub Actions run (Artifacts section).
- Sign the unsigned IPA with **FlareStore** before installing it on an iPhone. The workflow does not sign the app or create provisioning profiles.
- **Widget signing requirement:** FlareStore must sign both `STEPPIT.app` and the embedded `STEPPITWidget.appex`, preserving the App Group entitlement `group.se.steppit.shared` on **both** targets. If the signer removes this entitlement from either target, the widget cannot read the step/goal snapshot and will show its "Ingen synk ännu" fallback. Do not sign only the containing app while leaving the extension unsigned.
- After installation, open STEPPIT once and allow HealthKit to finish its first refresh; then add the STEPPIT widget to the Home Screen. Widget timelines refresh periodically and are also reloaded when the app publishes new values.
- A successful CI build verifies compilation and packaging, not HealthKit behavior or post-signing App Group access on a physical iPhone. HealthKit must be tested on-device with the user's own Apple Health data and permissions.

## Build setup
The repository includes an XcodeGen project specification. With Xcode and XcodeGen installed, run:
```sh
xcodegen generate
```
Then open `STEPPIT.xcodeproj`, select an iPhone simulator or connected device, and build. The CI device build disables code signing so that its IPA can be signed separately with FlareStore. HealthKit requires the HealthKit capability and usage description, both declared in the project configuration and entitlements file.

## Design rules
- Near-black / deep charcoal backgrounds.
- Warm amber and orange accents.
- Native SF typography with clear numeric hierarchy.
- Subtle motion; no distracting effects.
- Dynamic Type, VoiceOver labels, and sufficient contrast.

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
- Trends: rolling seven-day average, week-to-week comparison for the same elapsed days, and first-half vs second-half comparison of the 30-day period.
- Weekday pattern: average recorded steps for each weekday over the available 30-day window.
- Goals: editable daily step target from 1,000 to 30,000 in 500-step increments, persisted on device.
- Accessibility: VoiceOver labels for the main progress ring and metric/stat cards.
- Data interpretation: missing HealthKit buckets are represented as zero recorded steps; this must not be interpreted as proof of inactivity. HealthKit does not disclose read-permission status to the app, so a successful authorization request alone cannot confirm that read access was granted.

## Verification status
- GitHub Actions currently builds the iOS Simulator target without code signing.
- A successful simulator build verifies compilation, not HealthKit behavior on a physical iPhone.
- No signed IPA is produced by the current workflow. Physical-device installation requires a valid signing and provisioning setup.

## Build setup
The repository includes an XcodeGen project specification. With Xcode and XcodeGen installed, run:
```sh
xcodegen generate
```
Then open `STEPPIT.xcodeproj`, select an iPhone simulator or connected device, and build. A physical-device build requires valid Apple signing. HealthKit requires the HealthKit capability and usage description, both declared in the project configuration and entitlements file.

## Design rules
- Near-black / deep charcoal backgrounds.
- Warm amber and orange accents.
- Native SF typography with clear numeric hierarchy.
- Subtle motion; no distracting effects.
- Dynamic Type, VoiceOver labels, and sufficient contrast.

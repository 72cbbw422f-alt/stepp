# STEPPIT

A focused, premium step-counting app for iPhone, with Apple Watch support planned for a later phase.

## Product direction
- **Platform:** iPhone first; Apple Watch companion later.
- **Design:** cinematic dark interface — near-black surfaces, warm amber/orange glow, luminous progress ring, restrained glass-like cards, elegant typography.
- **Primary data source:** Apple Health via HealthKit.
- **Core principle:** fast, glanceable, dependable. No social feed, ads, or unnecessary gamification.

## Version 1
- Today: step count, configurable daily goal, progress, walking/running distance, active energy, exercise minutes.
- Week: seven-day step chart and daily totals.
- History: daily summaries.
- Goals: editable daily step target.
- Health permissions: clear explanation and graceful handling when access is denied or data is unavailable.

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

# STEPPIT

A focused, premium step-counting app for iPhone, with Apple Watch support planned for a later phase.

## Product direction

- **Platform:** iPhone first; Apple Watch companion later.
- **Design:** cinematic dark interface inspired by the approved Luma concept — near-black surfaces, warm amber/orange glow, luminous progress ring, restrained glass-like cards, and elegant typography.
- **Primary data source:** Apple Health via HealthKit.
- **Core principle:** fast, glanceable, dependable. No social feed, ads, or unnecessary gamification.

## Version 1 scope

- Today: step count, configurable daily goal, progress, walking/running distance, active energy, and exercise minutes.
- Week: seven-day step chart and daily totals.
- History: date-based daily summaries.
- Goals: editable daily step target.
- Health permissions: clear explanation and graceful handling when access is denied or data is unavailable.

## Technical direction

- SwiftUI for the interface.
- HealthKit for health data.
- Keep HealthKit access behind a small service layer so views remain testable.
- Use HealthKit cumulative statistics queries for daily totals and date-based statistics for history.
- Store only app preferences locally; do not duplicate HealthKit samples in a second database.
- Watch support will be a separate target in a later phase, sharing design tokens and goal semantics.

## Build setup

The repository includes an XcodeGen project specification. With Xcode and XcodeGen installed, generate the Xcode project using:

```sh
xcodegen generate
```

Then open `STEPPIT.xcodeproj`, select an iPhone simulator or connected device, and build. A physical-device build requires valid Apple signing. HealthKit requires the HealthKit capability and the usage-description string, both declared in the project configuration and entitlements file.

## Design rules

- Backgrounds: near-black / deep charcoal.
- Accent: warm amber and orange, used for progress and emphasis.
- Typography: native SF rounded/system typography; large numeric hierarchy.
- Motion: subtle progress animation only; avoid distracting effects.
- Accessibility: Dynamic Type, VoiceOver labels, and sufficient contrast.

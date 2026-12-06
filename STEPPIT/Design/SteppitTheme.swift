import SwiftUI

enum SteppitTheme {
    static let background = Color(red: 0.035, green: 0.035, blue: 0.04)
    static let surface = Color(red: 0.085, green: 0.078, blue: 0.075)
    static let elevatedSurface = Color(red: 0.12, green: 0.105, blue: 0.095)
    static let amber = Color(red: 1.0, green: 0.56, blue: 0.18)
    static let orange = Color(red: 1.0, green: 0.34, blue: 0.08)
    static let mutedText = Color.white.opacity(0.58)
    static let hairline = Color.white.opacity(0.09)

    static let warmGradient = LinearGradient(
        colors: [amber, orange],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

private struct DailyStepGoalKey: EnvironmentKey {
    static let defaultValue: Binding<Int> = .constant(10_000)
}

extension EnvironmentValues {
    var dailyStepGoal: Binding<Int> {
        get { self[DailyStepGoalKey.self] }
        set { self[DailyStepGoalKey.self] = newValue }
    }
}

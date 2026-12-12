import SwiftUI
import WidgetKit

@main
struct STEPPITApp: App {
    @StateObject private var healthStore = StepHealthStore()
    @AppStorage("dailyStepGoal") private var dailyStepGoal = 10_000

    private func syncWidgetSnapshot() {
        let defaults = UserDefaults(suiteName: "group.se.steppit.shared")
        defaults?.set(Int(healthStore.todaySteps.rounded()), forKey: "widgetSteps")
        defaults?.set(dailyStepGoal, forKey: "widgetGoal")
        WidgetCenter.shared.reloadTimelines(ofKind: "SteppitWidget")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(healthStore)
                .environment(\.dailyStepGoal, $dailyStepGoal)
                .preferredColorScheme(.dark)
                .onAppear { syncWidgetSnapshot() }
                .onChange(of: healthStore.todaySteps) { _, _ in syncWidgetSnapshot() }
                .onChange(of: dailyStepGoal) { _, _ in syncWidgetSnapshot() }
        }
    }
}

import SwiftUI

@main
struct STEPPITApp: App {
    @StateObject private var healthStore = StepHealthStore()
    @AppStorage("dailyStepGoal") private var dailyStepGoal = 10_000

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(healthStore)
                .environment(\.dailyStepGoal, $dailyStepGoal)
                .preferredColorScheme(.dark)
        }
    }
}

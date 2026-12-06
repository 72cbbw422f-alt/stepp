import Foundation
import HealthKit

@MainActor
final class StepHealthStore: ObservableObject {
    @Published private(set) var todaySteps: Double = 0
    @Published private(set) var isAvailable = HKHealthStore.isHealthDataAvailable()
    @Published private(set) var authorizationRequested = false
    @Published private(set) var isLoading = false
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var errorMessage: String?

    private let healthStore = HKHealthStore()
    private let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount)!

    func requestAccessAndRefresh() async {
        guard isAvailable else {
            errorMessage = "Apple Hälsa är inte tillgängligt på den här enheten."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            try await healthStore.requestAuthorization(toShare: [], read: [stepType])
            authorizationRequested = true
            await refreshToday()
        } catch {
            errorMessage = "Kunde inte ansluta till Apple Hälsa. Kontrollera behörigheterna och försök igen."
        }
    }

    func refreshToday() async {
        guard isAvailable else { return }

        isLoading = true
        defer { isLoading = false }

        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(
            withStart: start,
            end: Date(),
            options: .strictStartDate
        )

        do {
            let total = try await cumulativeSum(
                for: stepType,
                predicate: predicate,
                interval: DateComponents(day: 1)
            )
            todaySteps = total
            lastUpdated = Date()
            errorMessage = nil
        } catch {
            errorMessage = "Stegdata kunde inte läsas från Apple Hälsa ännu."
        }
    }

    private func cumulativeSum(
        for quantityType: HKQuantityType,
        predicate: NSPredicate,
        interval: DateComponents
    ) async throws -> Double {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: quantityType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let total = statistics?
                    .sumQuantity()?
                    .doubleValue(for: .count()) ?? 0
                continuation.resume(returning: total)
            }
            healthStore.execute(query)
        }
    }
}

import Foundation
import HealthKit
import Combine

struct DailyStepTotal: Identifiable {
    let date: Date
    let steps: Double
    var id: Date { date }
}

@MainActor
final class StepHealthStore: ObservableObject {
    @Published private(set) var todaySteps: Double = 0
    @Published private(set) var todayDistanceMeters: Double = 0
    @Published private(set) var todayActiveEnergy: Double = 0
    @Published private(set) var todayExerciseMinutes: Double = 0
    @Published private(set) var week: [DailyStepTotal] = []
    @Published private(set) var isAvailable = HKHealthStore.isHealthDataAvailable()
    @Published private(set) var authorizationRequested = false
    @Published private(set) var isLoading = false
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var errorMessage: String?

    private let healthStore = HKHealthStore()
    private let steps = HKObjectType.quantityType(forIdentifier: .stepCount)!
    private let distance = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!
    private let energy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!
    private let exercise = HKObjectType.quantityType(forIdentifier: .appleExerciseTime)!

    func requestAccessAndRefresh() async {
        guard isAvailable else {
            errorMessage = "Apple Hälsa är inte tillgängligt på den här enheten."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            try await healthStore.requestAuthorization(
                toShare: [],
                read: [steps, distance, energy, exercise]
            )
            authorizationRequested = true
            await refreshAll()
        } catch {
            errorMessage = "Kunde inte ansluta till Apple Hälsa. Kontrollera behörigheterna och försök igen."
        }
    }

    func refreshAll() async {
        guard isAvailable else { return }
        isLoading = true
        defer { isLoading = false }

        let now = Date()
        let start = Calendar.current.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(
            withStart: start,
            end: now,
            options: .strictStartDate
        )

        do {
            async let stepValue = sum(steps, predicate: predicate, unit: .count())
            async let distanceValue = sum(distance, predicate: predicate, unit: .meter())
            async let energyValue = sum(energy, predicate: predicate, unit: .kilocalorie())
            async let exerciseValue = sum(exercise, predicate: predicate, unit: .minute())

            todaySteps = try await stepValue
            todayDistanceMeters = try await distanceValue
            todayActiveEnergy = try await energyValue
            todayExerciseMinutes = try await exerciseValue
            week = try await fetchWeek(endingAt: now)
            lastUpdated = Date()
            errorMessage = nil
        } catch {
            errorMessage = "Vissa hälsodata kunde inte läsas. Kontrollera åtkomsten i Inställningar > Hälsa."
        }
    }

    private func sum(
        _ type: HKQuantityType,
        predicate: NSPredicate,
        unit: HKUnit
    ) async throws -> Double {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let value = statistics?.sumQuantity()?.doubleValue(for: unit) ?? 0
                continuation.resume(returning: value)
            }
            healthStore.execute(query)
        }
    }

    private func fetchWeek(endingAt date: Date) async throws -> [DailyStepTotal] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let start = calendar.date(byAdding: .day, value: -6, to: today)!
        var components = calendar.dateComponents([.year, .month, .day], from: start)
        components.hour = 0

        return try await withCheckedThrowingContinuation { continuation in
            let predicate = HKQuery.predicateForSamples(
                withStart: start,
                end: calendar.date(byAdding: .day, value: 1, to: today),
                options: .strictStartDate
            )
            let query = HKStatisticsCollectionQuery(
                quantityType: steps,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
                anchorDate: calendar.startOfDay(for: start),
                intervalComponents: DateComponents(day: 1)
            )

            query.initialResultsHandler = { _, collection, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                var totals: [DailyStepTotal] = []
                collection?.enumerateStatistics(from: start, to: calendar.date(byAdding: .day, value: 1, to: today)!) { statistics, _ in
                    let count = statistics.sumQuantity()?.doubleValue(for: .count()) ?? 0
                    totals.append(DailyStepTotal(date: statistics.startDate, steps: count))
                }
                continuation.resume(returning: totals.sorted { $0.date < $1.date })
            }
            healthStore.execute(query)
        }
    }
}

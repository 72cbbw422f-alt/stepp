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
    @Published private(set) var yesterdaySteps: Double = 0
    @Published private(set) var todayDistanceMeters: Double = 0
    @Published private(set) var todayActiveEnergy: Double = 0
    @Published private(set) var todayExerciseMinutes: Double = 0
    @Published private(set) var week: [DailyStepTotal] = []
    @Published private(set) var history: [DailyStepTotal] = []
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
        do {
            try await healthStore.requestAuthorization(toShare: [], read: [steps, distance, energy, exercise])
            authorizationRequested = true
            await refreshAll()
        } catch {
            errorMessage = "Apple Hälsa: \(error.localizedDescription)"
        }
    }

    func refreshAll() async {
        guard isAvailable, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let now = Date()
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        guard let yesterdayStart = calendar.date(byAdding: .day, value: -1, to: start),
              let sameTimeYesterday = calendar.date(byAdding: .day, value: -1, to: now) else { return }
        let todayPredicate = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)
        // Compare equal elapsed portions of the two days, not today's partial total
        // against all of yesterday. Calendar arithmetic preserves local clock time
        // across daylight-saving transitions.
        let yesterdayPredicate = HKQuery.predicateForSamples(
            withStart: yesterdayStart,
            end: sameTimeYesterday,
            options: .strictStartDate
        )

        do {
            async let stepValue = sum(steps, predicate: todayPredicate, unit: .count())
            async let yesterdayValue = sum(steps, predicate: yesterdayPredicate, unit: .count())
            async let distanceValue = sum(distance, predicate: todayPredicate, unit: .meter())
            async let energyValue = sum(energy, predicate: todayPredicate, unit: .kilocalorie())
            async let exerciseValue = sum(exercise, predicate: todayPredicate, unit: .minute())

            // Publish a coherent snapshot only after every query succeeds.
            // If one query fails, keep the previous complete snapshot rather than
            // mixing fresh values with stale history or metrics.
            let values = try await (
                stepValue,
                yesterdayValue,
                distanceValue,
                energyValue,
                exerciseValue
            )
            let historyValues = try await fetchDailyTotals(days: 30, endingAt: now)

            todaySteps = values.0
            yesterdaySteps = values.1
            todayDistanceMeters = values.2
            todayActiveEnergy = values.3
            todayExerciseMinutes = values.4
            history = historyValues
            week = Array(historyValues.suffix(7))
            lastUpdated = Date()
            errorMessage = nil
        } catch {
            errorMessage = "Apple Hälsa: \(error.localizedDescription)"
        }
    }

    private func sum(_ type: HKQuantityType, predicate: NSPredicate, unit: HKUnit) async throws -> Double {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Double, Error>) in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, statistics, error in
                if let error {
                    // HealthKit reports errorNoData when no samples match a valid
                    // date predicate. For dashboard totals this is a real zero,
                    // not a failed refresh.
                    if let healthError = error as? HKError,
                       healthError.code == .errorNoData {
                        continuation.resume(returning: 0)
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }
                continuation.resume(returning: statistics?.sumQuantity()?.doubleValue(for: unit) ?? 0)
            }
            healthStore.execute(query)
        }
    }

    private func fetchDailyTotals(days: Int, endingAt date: Date) async throws -> [DailyStepTotal] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        guard let start = calendar.date(byAdding: .day, value: -(days - 1), to: today),
              let end = calendar.date(byAdding: .day, value: 1, to: today) else {
            return []
        }

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[DailyStepTotal], Error>) in
            let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
            let query = HKStatisticsCollectionQuery(
                quantityType: steps,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
                anchorDate: start,
                intervalComponents: DateComponents(day: 1)
            )
            query.initialResultsHandler = { _, collection, error in
                if let error {
                    // An empty history interval is valid. Return a complete zero
                    // series so the dashboard can render and explain the empty data.
                    if let healthError = error as? HKError,
                       healthError.code == .errorNoData {
                        var emptyHistory: [DailyStepTotal] = []
                        for offset in 0..<days {
                            if let day = calendar.date(byAdding: .day, value: offset, to: start) {
                                emptyHistory.append(DailyStepTotal(date: calendar.startOfDay(for: day), steps: 0))
                            }
                        }
                        continuation.resume(returning: emptyHistory)
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }
                var totalsByDay: [Date: Double] = [:]
                collection?.enumerateStatistics(from: start, to: end) { statistics, _ in
                    let day = calendar.startOfDay(for: statistics.startDate)
                    let count = statistics.sumQuantity()?.doubleValue(for: .count()) ?? 0
                    totalsByDay[day] = count
                }

                // Build a complete calendar series. Missing HealthKit buckets are shown as
                // zero recorded steps; this does not prove that the user was inactive.
                var completeHistory: [DailyStepTotal] = []
                for offset in 0..<days {
                    guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
                    let normalizedDay = calendar.startOfDay(for: day)
                    completeHistory.append(
                        DailyStepTotal(date: normalizedDay, steps: totalsByDay[normalizedDay] ?? 0)
                    )
                }
                continuation.resume(returning: completeHistory)
            }
            healthStore.execute(query)
        }
    }
}
//
//  HealthKitManager.swift
//  WorkoutTracker
//
//  Apple Health integration: reads today's activity/vitals for the Health
//  tab, and (when sync is turned on) writes completed workouts and logged
//  meals to Health so they show up alongside data from other apps.
//
//  Requires adding the HealthKit capability in Xcode (Signing & Capabilities)
//  plus `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription`
//  entries in the target's Info settings before this will compile/run on device.
//

import Foundation
import HealthKit
import Observation

struct HealthSnapshot {
    var steps: Int?
    var activeEnergyKcal: Int?
    var restingHeartRate: Int?
    var weightKg: Double?
    var heightCm: Double?

    static let empty = HealthSnapshot()
}

@Observable
final class HealthKitManager {

    private let store = HKHealthStore()

    /// Whether HealthKit is available on this device at all (it isn't on iPad
    /// pre-iPadOS 17, or in some restricted configurations).
    let isHealthDataAvailable = HKHealthStore.isHealthDataAvailable()

    /// Persisted so a returning user doesn't get asked to "Connect to Apple
    /// Health" again on every app launch. HealthKit's own authorizationStatus
    /// API only reliably reports state for *share* (write) types — read-only
    /// permission status is intentionally hidden from apps for privacy — so
    /// we remember our own "the user already granted this" flag instead.
    private(set) var isAuthorized: Bool {
        didSet { UserDefaults.standard.set(isAuthorized, forKey: Keys.isAuthorized) }
    }

    /// Whether the app should push completed workouts / logged food to Health.
    /// Off by default even after authorization, so nothing is written until
    /// the user explicitly opts in from Settings.
    var syncEnabled: Bool {
        didSet { UserDefaults.standard.set(syncEnabled, forKey: Keys.syncEnabled) }
    }

    private(set) var snapshot: HealthSnapshot = .empty
    private(set) var lastError: String?

    /// Daily step totals and weigh-ins for the last ~60 days, used by the
    /// Dashboard's trend highlights (current period + the one before it).
    private(set) var stepHistory: [DailyValue] = []
    private(set) var weightHistory: [DailyValue] = []

    private enum Keys {
        static let syncEnabled = "healthSyncEnabled"
        static let isAuthorized = "healthKitIsAuthorized"
    }

    // MARK: - Types

    private let stepsType = HKQuantityType.quantityType(forIdentifier: .stepCount)!
    private let activeEnergyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!
    private let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate)!
    private let bodyMassType = HKQuantityType.quantityType(forIdentifier: .bodyMass)!
    private let heightType = HKQuantityType.quantityType(forIdentifier: .height)!
    private let dietaryEnergyType = HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed)!
    private let dietaryProteinType = HKQuantityType.quantityType(forIdentifier: .dietaryProtein)!
    private let dietaryCarbType = HKQuantityType.quantityType(forIdentifier: .dietaryCarbohydrates)!
    private let dietaryFatType = HKQuantityType.quantityType(forIdentifier: .dietaryFatTotal)!
    private let workoutType = HKObjectType.workoutType()

    private var readTypes: Set<HKObjectType> {
        [stepsType, activeEnergyType, heartRateType, bodyMassType, heightType, workoutType]
    }

    private var shareTypes: Set<HKSampleType> {
        [workoutType, dietaryEnergyType, dietaryProteinType, dietaryCarbType, dietaryFatType, bodyMassType]
    }

    init() {
        syncEnabled = UserDefaults.standard.bool(forKey: Keys.syncEnabled)
        isAuthorized = UserDefaults.standard.bool(forKey: Keys.isAuthorized)
    }

    // MARK: - Authorization

    @MainActor
    func requestAuthorization() async {
        guard isHealthDataAvailable else {
            lastError = "Health data isn't available on this device."
            return
        }
        // HKHealthStore.requestAuthorization crashes the whole app (a hard,
        // uncatchable precondition failure — not a throwable Swift error) if
        // the target's Info.plist is missing the HealthKit usage-description
        // strings. Check for them ourselves first so a misconfigured build
        // shows a message instead of dying. See SETUP.md step 4.
        let missingKeys = [
            "NSHealthShareUsageDescription",
            "NSHealthUpdateUsageDescription"
        ].filter { key in
            let value = Bundle.main.object(forInfoDictionaryKey: key) as? String
            return value == nil || value?.isEmpty == true
        }
        guard missingKeys.isEmpty else {
            lastError = "Apple Health isn't configured yet in Xcode: add the Health Share/Update " +
                "Usage Description keys and the HealthKit capability (see SETUP.md step 4), " +
                "then rebuild the app. Missing: \(missingKeys.joined(separator: ", "))."
            return
        }
        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
            isAuthorized = true
            lastError = nil
            await refreshSnapshot()
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Reconciles our remembered "connected" flag with what HealthKit itself
    /// says. `.unnecessary` means iOS has already shown the permission sheet
    /// for every type we use (whatever the user answered), so there's nothing
    /// left to ask and we must not show "Connect" again. This also covers a
    /// reinstall or wiped UserDefaults, where our own flag is gone but the
    /// sheet was already answered. We never flip the flag back to false here:
    /// iOS deliberately hides read-permission denials from apps, and a denied
    /// read simply shows "—" for those stats. Call once at launch.
    @MainActor
    func syncAuthorizationState() async {
        guard isHealthDataAvailable else { return }
        let status: HKAuthorizationRequestStatus? = await withCheckedContinuation { continuation in
            store.getRequestStatusForAuthorization(toShare: shareTypes, read: readTypes) { status, _ in
                continuation.resume(returning: status)
            }
        }
        if status == .unnecessary { isAuthorized = true }
    }

    // MARK: - Reading today's snapshot

    @MainActor
    func refreshSnapshot() async {
        guard isHealthDataAvailable else { return }
        async let steps = sumToday(stepsType, unit: .count())
        async let energy = sumToday(activeEnergyType, unit: .kilocalorie())
        async let heartRate = mostRecent(heartRateType, unit: HKUnit.count().unitDivided(by: .minute()))
        async let weight = mostRecent(bodyMassType, unit: .gramUnit(with: .kilo))
        async let height = mostRecent(heightType, unit: .meterUnit(with: .centi))

        let (s, e, hr, w, h) = await (steps, energy, heartRate, weight, height)
        snapshot = HealthSnapshot(
            steps: s.map { Int($0) },
            activeEnergyKcal: e.map { Int($0) },
            restingHeartRate: hr.map { Int($0) },
            weightKg: w,
            heightCm: h
        )
    }

    private func sumToday(_ type: HKQuantityType, unit: HKUnit) async -> Double? {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
                continuation.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    private func mostRecent(_ type: HKQuantityType, unit: HKUnit) async -> Double? {
        await withCheckedContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
            let query = HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let value = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            store.execute(query)
        }
    }

    // MARK: - Reading history (for trends)

    @MainActor
    func refreshTrends(days: Int = 60) async {
        guard isHealthDataAvailable, isAuthorized else { return }
        async let steps = dailySums(stepsType, unit: .count(), days: days)
        async let weights = weightSamples(days: days)
        let (s, w) = await (steps, weights)
        stepHistory = s
        weightHistory = w
    }

    /// One total per day for the last `days` days (days with no data are omitted).
    private func dailySums(_ type: HKQuantityType, unit: HKUnit, days: Int) async -> [DailyValue] {
        let cal = Calendar.current
        let end = Date()
        guard let start = cal.date(byAdding: .day, value: -(days - 1), to: cal.startOfDay(for: end)) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
                anchorDate: start,
                intervalComponents: DateComponents(day: 1)
            )
            query.initialResultsHandler = { _, results, _ in
                var values: [DailyValue] = []
                results?.enumerateStatistics(from: start, to: end) { stats, _ in
                    if let sum = stats.sumQuantity()?.doubleValue(for: unit) {
                        values.append(DailyValue(date: stats.startDate, value: sum))
                    }
                }
                continuation.resume(returning: values)
            }
            store.execute(query)
        }
    }

    /// Body-mass samples for the last `days` days, reduced to the latest one per day.
    private func weightSamples(days: Int) async -> [DailyValue] {
        let cal = Calendar.current
        let end = Date()
        guard let start = cal.date(byAdding: .day, value: -(days - 1), to: cal.startOfDay(for: end)) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
            let query = HKSampleQuery(sampleType: bodyMassType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, samples, _ in
                var byDay: [Date: Double] = [:]
                for case let sample as HKQuantitySample in samples ?? [] {
                    byDay[cal.startOfDay(for: sample.startDate)] = sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
                }
                let values = byDay.map { DailyValue(date: $0.key, value: $0.value) }.sorted { $0.date < $1.date }
                continuation.resume(returning: values)
            }
            store.execute(query)
        }
    }

    // MARK: - Writing workouts

    /// Saves a completed session as an HKWorkout. No-ops if sync is off or
    /// authorization hasn't been granted, so callers can always call this
    /// unconditionally after a workout finishes.
    func saveWorkout(_ session: WorkoutSession) async {
        guard isAuthorized, syncEnabled, isHealthDataAvailable else { return }

        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())

        do {
            try await builder.beginCollection(at: session.startDate)
            try await builder.endCollection(at: session.endDate)
            _ = try await builder.finishWorkout()
        } catch {
            await MainActor.run { lastError = error.localizedDescription }
        }
    }

    // MARK: - Writing nutrition

    /// Saves a logged food entry's macros as Health dietary samples. No-ops
    /// if sync is off or authorization hasn't been granted.
    func saveNutrition(_ entry: FoodLogEntry) async {
        guard isAuthorized, syncEnabled, isHealthDataAvailable else { return }

        var samples: [HKQuantitySample] = []
        func sample(_ type: HKQuantityType, unit: HKUnit, value: Double) {
            guard value > 0 else { return }
            let quantity = HKQuantity(unit: unit, doubleValue: value)
            samples.append(HKQuantitySample(type: type, quantity: quantity, start: entry.date, end: entry.date))
        }
        sample(dietaryEnergyType, unit: .kilocalorie(), value: entry.macros.calories)
        sample(dietaryProteinType, unit: .gram(), value: entry.macros.proteinG)
        sample(dietaryCarbType, unit: .gram(), value: entry.macros.carbsG)
        sample(dietaryFatType, unit: .gram(), value: entry.macros.fatG)

        guard !samples.isEmpty else { return }
        do {
            try await store.save(samples)
        } catch {
            await MainActor.run { lastError = error.localizedDescription }
        }
    }
}

import Foundation
import HealthKit

final class HealthKitHostApi: HealthDataHostApi {
  private let store = HKHealthStore()

  func availability() throws -> HealthBridgeAvailability {
    HKHealthStore.isHealthDataAvailable() ? .available : .unavailable
  }

  func requestReadAuthorization(
    metrics: [HealthBridgeMetric],
    completion: @escaping (Result<[HealthBridgeMetric], Error>) -> Void
  ) {
    guard HKHealthStore.isHealthDataAvailable() else {
      completion(.success([]))
      return
    }
    let readTypes = Set(metrics.compactMap(objectType))
    store.requestAuthorization(toShare: [], read: readTypes) { success, error in
      DispatchQueue.main.async {
        if let error {
          completion(.failure(error))
        } else {
          completion(.success(success ? metrics : []))
        }
      }
    }
  }

  func readRecords(
    metrics: [HealthBridgeMetric],
    startMillis: Int64,
    endMillis: Int64,
    completion: @escaping (Result<[HealthBridgeRecord], Error>) -> Void
  ) {
    let start = Date(timeIntervalSince1970: Double(startMillis) / 1000)
    let end = Date(timeIntervalSince1970: Double(endMillis) / 1000)
    let predicate = HKQuery.predicateForSamples(
      withStart: start,
      end: end,
      options: [.strictStartDate]
    )
    let group = DispatchGroup()
    let lock = NSLock()
    var records: [HealthBridgeRecord] = []
    var firstError: Error?

    for metric in metrics {
      guard let type = objectType(metric) else { continue }
      group.enter()
      let query = HKSampleQuery(
        sampleType: type,
        predicate: predicate,
        limit: 100_000,
        sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
      ) { [weak self] _, samples, error in
        defer { group.leave() }
        lock.lock()
        defer { lock.unlock() }
        if let error {
          firstError = firstError ?? error
          return
        }
        records.append(contentsOf: (samples ?? []).compactMap { self?.record(from: $0, metric: metric) })
      }
      store.execute(query)
    }

    group.notify(queue: .main) {
      if let firstError {
        completion(.failure(firstError))
      } else {
        completion(.success(records))
      }
    }
  }

  private func objectType(_ metric: HealthBridgeMetric) -> HKSampleType? {
    switch metric {
    case .steps:
      return HKObjectType.quantityType(forIdentifier: .stepCount)
    case .workout:
      return HKObjectType.workoutType()
    case .activeEnergy:
      return HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)
    case .sleep:
      return HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
    case .heartRate:
      return HKObjectType.quantityType(forIdentifier: .heartRate)
    case .restingHeartRate:
      return HKObjectType.quantityType(forIdentifier: .restingHeartRate)
    case .hrv:
      return HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)
    case .height:
      return HKObjectType.quantityType(forIdentifier: .height)
    case .weight:
      return HKObjectType.quantityType(forIdentifier: .bodyMass)
    case .bodyFat:
      return HKObjectType.quantityType(forIdentifier: .bodyFatPercentage)
    case .respiratoryRate:
      return HKObjectType.quantityType(forIdentifier: .respiratoryRate)
    case .oxygenSaturation:
      return HKObjectType.quantityType(forIdentifier: .oxygenSaturation)
    }
  }

  private func record(from sample: HKSample, metric: HealthBridgeMetric) -> HealthBridgeRecord? {
    let measurement: (Double, String)?
    if let quantity = sample as? HKQuantitySample {
      let unit = quantityUnit(metric)
      let rawValue = quantity.quantity.doubleValue(for: unit.0)
      measurement = (
        metric == .bodyFat || metric == .oxygenSaturation
          ? rawValue * 100
          : rawValue,
        unit.1
      )
    } else if let workout = sample as? HKWorkout {
      measurement = (workout.duration / 60, "min")
    } else if let category = sample as? HKCategorySample, metric == .sleep,
      [
        HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
        HKCategoryValueSleepAnalysis.asleepCore.rawValue,
        HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
        HKCategoryValueSleepAnalysis.asleepREM.rawValue,
      ].contains(category.value)
    {
      measurement = (sample.endDate.timeIntervalSince(sample.startDate) / 3600, "h")
    } else {
      measurement = nil
    }
    guard let measurement else { return nil }
    return HealthBridgeRecord(
      metric: metric,
      value: measurement.0,
      unit: measurement.1,
      startMillis: Int64(sample.startDate.timeIntervalSince1970 * 1000),
      endMillis: Int64(sample.endDate.timeIntervalSince1970 * 1000),
      source: sample.sourceRevision.source.bundleIdentifier,
      externalId: sample.uuid.uuidString
    )
  }

  private func quantityUnit(_ metric: HealthBridgeMetric) -> (HKUnit, String) {
    switch metric {
    case .steps:
      return (.count(), "count")
    case .activeEnergy:
      return (.kilocalorie(), "kcal")
    case .heartRate, .restingHeartRate:
      return (.count().unitDivided(by: .minute()), "bpm")
    case .hrv:
      return (.secondUnit(with: .milli), "ms")
    case .height:
      return (.meterUnit(with: .centi), "cm")
    case .weight:
      return (.gramUnit(with: .kilo), "kg")
    case .bodyFat:
      return (.percent(), "%")
    case .respiratoryRate:
      return (.count().unitDivided(by: .minute()), "breaths/min")
    case .oxygenSaturation:
      return (.percent(), "%")
    case .workout, .sleep:
      return (.count(), "count")
    }
  }
}

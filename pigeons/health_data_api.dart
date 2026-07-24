import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/core/native/health_data_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut:
        'android/app/src/main/kotlin/com/carepilot/mobile/HealthDataApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.carepilot.mobile'),
    swiftOut: 'ios/Runner/HealthDataApi.g.swift',
    swiftOptions: SwiftOptions(),
    dartPackageName: 'carepilot',
  ),
)
enum HealthBridgeAvailability { available, unavailable, needsInstall }

enum HealthBridgeMetric {
  steps,
  workout,
  activeEnergy,
  sleep,
  heartRate,
  restingHeartRate,
  hrv,
  height,
  weight,
  bodyFat,
  respiratoryRate,
  oxygenSaturation,
}

class HealthBridgeRecord {
  HealthBridgeRecord({
    required this.metric,
    required this.value,
    required this.unit,
    required this.startMillis,
    required this.endMillis,
    required this.source,
    required this.externalId,
  });

  HealthBridgeMetric metric;
  double value;
  String unit;
  int startMillis;
  int endMillis;
  String source;
  String externalId;
}

@HostApi()
abstract class HealthDataHostApi {
  HealthBridgeAvailability availability();

  @async
  List<HealthBridgeMetric> requestReadAuthorization(
    List<HealthBridgeMetric> metrics,
  );

  @async
  List<HealthBridgeRecord> readRecords(
    List<HealthBridgeMetric> metrics,
    int startMillis,
    int endMillis,
  );
}

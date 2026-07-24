package com.carepilot.mobile

import android.os.Bundle
import android.view.WindowManager
import androidx.activity.result.ActivityResultLauncher
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.BodyFatRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.HeartRateVariabilityRmssdRecord
import androidx.health.connect.client.records.HeightRecord
import androidx.health.connect.client.records.OxygenSaturationRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.RespiratoryRateRecord
import androidx.health.connect.client.records.RestingHeartRateRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import java.time.Instant
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlin.reflect.KClass

class MainActivity : FlutterFragmentActivity(), HealthDataHostApi {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var permissionCallback: ((Result<List<HealthBridgeMetric>>) -> Unit)? = null
    private lateinit var permissionLauncher: ActivityResultLauncher<Set<String>>

    private val client: HealthConnectClient?
        get() = if (HealthConnectClient.getSdkStatus(this) == HealthConnectClient.SDK_AVAILABLE) {
            HealthConnectClient.getOrCreate(this)
        } else {
            null
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        permissionLauncher = registerForActivityResult(
            PermissionController.createRequestPermissionResultContract(),
        ) { granted ->
            val callback = permissionCallback
            permissionCallback = null
            val metrics = HealthBridgeMetric.entries.filter { permission(it) in granted }
            callback?.invoke(Result.success(metrics))
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        HealthDataHostApi.setUp(flutterEngine.dartExecutor.binaryMessenger, this)
    }

    override fun availability(): HealthBridgeAvailability =
        when (HealthConnectClient.getSdkStatus(this)) {
            HealthConnectClient.SDK_AVAILABLE -> HealthBridgeAvailability.AVAILABLE
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED ->
                HealthBridgeAvailability.NEEDS_INSTALL
            else -> HealthBridgeAvailability.UNAVAILABLE
        }

    override fun requestReadAuthorization(
        metrics: List<HealthBridgeMetric>,
        callback: (Result<List<HealthBridgeMetric>>) -> Unit,
    ) {
        if (client == null) {
            callback(Result.success(emptyList()))
            return
        }
        if (permissionCallback != null) {
            callback(Result.failure(IllegalStateException("A permission request is already active")))
            return
        }
        permissionCallback = callback
        permissionLauncher.launch(metrics.map(::permission).toSet())
    }

    override fun readRecords(
        metrics: List<HealthBridgeMetric>,
        startMillis: Long,
        endMillis: Long,
        callback: (Result<List<HealthBridgeRecord>>) -> Unit,
    ) {
        val healthClient = client
        if (healthClient == null) {
            callback(Result.success(emptyList()))
            return
        }
        scope.launch {
            try {
                val start = Instant.ofEpochMilli(startMillis)
                val end = Instant.ofEpochMilli(endMillis)
                val records = metrics.flatMap { readMetric(healthClient, it, start, end) }
                runOnUiThread { callback(Result.success(records)) }
            } catch (error: Throwable) {
                runOnUiThread { callback(Result.failure(error)) }
            }
        }
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    private suspend fun readMetric(
        healthClient: HealthConnectClient,
        metric: HealthBridgeMetric,
        start: Instant,
        end: Instant,
    ): List<HealthBridgeRecord> {
        val range = TimeRangeFilter.between(start, end)
        return when (metric) {
            HealthBridgeMetric.STEPS -> readAll(healthClient, StepsRecord::class, range).map {
                it.intervalRecord(metric, it.count.toDouble(), "count", it.startTime, it.endTime)
            }
            HealthBridgeMetric.WORKOUT -> readAll(healthClient, ExerciseSessionRecord::class, range).map {
                it.intervalRecord(
                    metric,
                    (it.endTime.epochSecond - it.startTime.epochSecond) / 60.0,
                    "min",
                    it.startTime,
                    it.endTime,
                )
            }
            HealthBridgeMetric.ACTIVE_ENERGY -> readAll(healthClient, ActiveCaloriesBurnedRecord::class, range).map {
                it.intervalRecord(metric, it.energy.inKilocalories, "kcal", it.startTime, it.endTime)
            }
            HealthBridgeMetric.SLEEP -> readAll(healthClient, SleepSessionRecord::class, range).map {
                val sleepSeconds = if (it.stages.isEmpty()) {
                    it.endTime.epochSecond - it.startTime.epochSecond
                } else {
                    it.stages
                        .filter { stage -> stage.stage in sleepingStageTypes }
                        .sumOf { stage -> stage.endTime.epochSecond - stage.startTime.epochSecond }
                }
                it.intervalRecord(
                    metric,
                    sleepSeconds / 3600.0,
                    "h",
                    it.startTime,
                    it.endTime,
                )
            }
            HealthBridgeMetric.HEART_RATE -> readAll(healthClient, HeartRateRecord::class, range).flatMap { record ->
                record.samples.mapIndexed { index, sample ->
                    HealthBridgeRecord(
                        metric,
                        sample.beatsPerMinute.toDouble(),
                        "bpm",
                        sample.time.toEpochMilli(),
                        sample.time.toEpochMilli(),
                        record.metadata.dataOrigin.packageName,
                        "${record.metadata.id}-$index",
                    )
                }
            }
            HealthBridgeMetric.RESTING_HEART_RATE -> readAll(healthClient, RestingHeartRateRecord::class, range).map {
                it.instantRecord(metric, it.beatsPerMinute.toDouble(), "bpm", it.time)
            }
            HealthBridgeMetric.HRV -> readAll(healthClient, HeartRateVariabilityRmssdRecord::class, range).map {
                it.instantRecord(metric, it.heartRateVariabilityMillis, "ms", it.time)
            }
            HealthBridgeMetric.HEIGHT -> readAll(healthClient, HeightRecord::class, range)
                .map { it.instantRecord(metric, it.height.inMeters * 100, "cm", it.time) }
            HealthBridgeMetric.WEIGHT -> readAll(healthClient, WeightRecord::class, range)
                .map { it.instantRecord(metric, it.weight.inKilograms, "kg", it.time) }
            HealthBridgeMetric.BODY_FAT -> readAll(healthClient, BodyFatRecord::class, range)
                .map { it.instantRecord(metric, it.percentage.value, "%", it.time) }
            HealthBridgeMetric.RESPIRATORY_RATE -> readAll(healthClient, RespiratoryRateRecord::class, range)
                .map { it.instantRecord(metric, it.rate, "breaths/min", it.time) }
            HealthBridgeMetric.OXYGEN_SATURATION -> readAll(healthClient, OxygenSaturationRecord::class, range)
                .map { it.instantRecord(metric, it.percentage.value, "%", it.time) }
        }
    }

    private suspend fun <T : Record> readAll(
        healthClient: HealthConnectClient,
        recordType: KClass<T>,
        range: TimeRangeFilter,
    ): List<T> {
        val result = mutableListOf<T>()
        var pageToken: String? = null
        do {
            val response = healthClient.readRecords(
                ReadRecordsRequest(
                    recordType = recordType,
                    timeRangeFilter = range,
                    pageSize = 1000,
                    pageToken = pageToken,
                ),
            )
            result.addAll(response.records.take(maxHealthRecordsPerMetric - result.size))
            pageToken = response.pageToken
        } while (pageToken != null && result.size < maxHealthRecordsPerMetric)
        return result
    }

    private fun permission(metric: HealthBridgeMetric): String = HealthPermission.getReadPermission(
        when (metric) {
            HealthBridgeMetric.STEPS -> StepsRecord::class
            HealthBridgeMetric.WORKOUT -> ExerciseSessionRecord::class
            HealthBridgeMetric.ACTIVE_ENERGY -> ActiveCaloriesBurnedRecord::class
            HealthBridgeMetric.SLEEP -> SleepSessionRecord::class
            HealthBridgeMetric.HEART_RATE -> HeartRateRecord::class
            HealthBridgeMetric.RESTING_HEART_RATE -> RestingHeartRateRecord::class
            HealthBridgeMetric.HRV -> HeartRateVariabilityRmssdRecord::class
            HealthBridgeMetric.HEIGHT -> HeightRecord::class
            HealthBridgeMetric.WEIGHT -> WeightRecord::class
            HealthBridgeMetric.BODY_FAT -> BodyFatRecord::class
            HealthBridgeMetric.RESPIRATORY_RATE -> RespiratoryRateRecord::class
            HealthBridgeMetric.OXYGEN_SATURATION -> OxygenSaturationRecord::class
        },
    )
}

private val sleepingStageTypes = setOf(
    SleepSessionRecord.STAGE_TYPE_SLEEPING,
    SleepSessionRecord.STAGE_TYPE_LIGHT,
    SleepSessionRecord.STAGE_TYPE_DEEP,
    SleepSessionRecord.STAGE_TYPE_REM,
)

private const val maxHealthRecordsPerMetric = 100_000

private fun Record.intervalRecord(
    metric: HealthBridgeMetric,
    value: Double,
    unit: String,
    start: Instant,
    end: Instant,
) = HealthBridgeRecord(
    metric,
    value,
    unit,
    start.toEpochMilli(),
    end.toEpochMilli(),
    metadata.dataOrigin.packageName,
    metadata.id,
)

private fun Record.instantRecord(
    metric: HealthBridgeMetric,
    value: Double,
    unit: String,
    time: Instant,
) = HealthBridgeRecord(
    metric,
    value,
    unit,
    time.toEpochMilli(),
    time.toEpochMilli(),
    metadata.dataOrigin.packageName,
    metadata.id,
)

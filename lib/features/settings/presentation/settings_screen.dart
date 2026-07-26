import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/ai/food_extraction_service.dart';
import '../../../core/application/carepilot_controller.dart';
import '../../../core/security/backup_service.dart';
import '../../../core/security/data_pack_verifier.dart';
import '../../../core/security/pdf_report_service.dart';
import '../../../core/security/share_cache_cleanup_service.dart';
import '../../../core/domain/fasting_plan.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../../l10n/health_report_copy.dart';
import '../../onboarding/presentation/onboarding_screen.dart';

const _shareCacheCleanup = CarePilotShareCacheCleanupService();

bool _isLocalVisionEndpoint(String value) {
  final endpoint = Uri.tryParse(value.trim());
  return endpoint != null && FoodExtractionService.isLocalEndpoint(endpoint);
}

bool _hasActiveMedicationSupplyThreshold(AppSnapshot snapshot) {
  final now = DateTime.now();
  return snapshot.medications.any(
    (medication) =>
        medication.isActiveOn(now) &&
        medication.supply?.reorderAtQuantity != null,
  );
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Einstellungen')),
    body: AsyncSnapshotView(
      builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _Section(
            title: 'Datenschutz',
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Profil und Einschränkungen bearbeiten'),
                subtitle: const Text(
                  'Ziel, Ernährungsform, Allergien, Sicherheitsmerkmale und Kalorienmodus.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        OnboardingScreen(initialProfile: snapshot.profile),
                  ),
                ),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.calendar_month_outlined),
                title: Text(
                  AppLocalizations.of(context)!.settingsCycleTrackingTitle,
                ),
                subtitle: Text(
                  AppLocalizations.of(context)!.settingsCycleTrackingSubtitle,
                ),
                value: snapshot.cycleTrackingEnabled,
                onChanged: (value) => ref
                    .read(carePilotControllerProvider.notifier)
                    .setCycleTrackingEnabled(value),
              ),
              const ListTile(
                leading: Icon(Icons.cloud_off),
                title: Text('Kein CarePilot-Backend'),
                subtitle: Text(
                  'Keine Konten, Werbung, Telemetrie oder automatische Cloud-Sicherung.',
                ),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.qr_code),
                title: const Text('Open Food Facts erlauben'),
                subtitle: const Text(
                  'Nur der gescannte GTIN-Barcode wird pro Anfrage übertragen.',
                ),
                value: snapshot.openFoodFactsEnabled,
                onChanged: (value) => ref
                    .read(carePilotControllerProvider.notifier)
                    .setOpenFoodFactsEnabled(value),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.manage_search_outlined),
                title: Text(
                  AppLocalizations.of(
                    context,
                  )!.settingsOpenFoodFactsTextSearchTitle,
                ),
                subtitle: Text(
                  AppLocalizations.of(
                    context,
                  )!.settingsOpenFoodFactsTextSearchSubtitle,
                ),
                value: snapshot.openFoodFactsTextSearchEnabled,
                onChanged: (value) => ref
                    .read(carePilotControllerProvider.notifier)
                    .setOpenFoodFactsTextSearchEnabled(value),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.medication_outlined),
                title: Text(
                  AppLocalizations.of(context)!.settingsRxNormLookupTitle,
                ),
                subtitle: Text(
                  AppLocalizations.of(context)!.settingsRxNormLookupSubtitle,
                ),
                value: snapshot.rxNormLookupEnabled,
                onChanged: (value) => ref
                    .read(carePilotControllerProvider.notifier)
                    .setRxNormLookupEnabled(value),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.fact_check_outlined),
                title: Text(
                  AppLocalizations.of(
                    context,
                  )!.settingsDsldSupplementLookupTitle,
                ),
                subtitle: Text(
                  AppLocalizations.of(
                    context,
                  )!.settingsDsldSupplementLookupSubtitle,
                ),
                value: snapshot.dsldSupplementLookupEnabled,
                onChanged: (value) => ref
                    .read(carePilotControllerProvider.notifier)
                    .setDsldSupplementLookupEnabled(value),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.phonelink_lock),
                title: const Text('App-Lock'),
                subtitle: const Text(
                  'Beim Öffnen mit Gerätecode, Fingerabdruck oder Face ID entsperren.',
                ),
                value: snapshot.appLockEnabled,
                onChanged: (value) => _setAppLock(context, ref, value),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Private Übersicht',
            children: [
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.favorite_outline),
                title: const Text('Dokumentationsübersicht anzeigen'),
                subtitle: const Text(
                  'Optional: zeigt nur lokal, an wie vielen Tagen du etwas dokumentiert hast. Keine Ziele, Punkte, Erinnerungen oder Verlustanzeige.',
                ),
                value: snapshot.consistencyOverviewEnabled,
                onChanged: (enabled) => ref
                    .read(carePilotControllerProvider.notifier)
                    .setConsistencyOverviewEnabled(enabled),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Optionales Fastenfenster',
            children: [
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.timelapse_outlined),
                title: const Text('Tägliches Fastenfenster anzeigen'),
                subtitle: Text(
                  snapshot.fastingPlan == null
                      ? 'Aus. CarePilot gibt keine Fasten- oder Ernährungsvorgabe.'
                      : '${snapshot.fastingPlan!.durationHours}:${snapshot.fastingPlan!.eatingWindowHours} Rhythmus ab ${_clock(snapshot.fastingPlan!)} Uhr.',
                ),
                value: snapshot.fastingPlan != null,
                onChanged: (enabled) => _configureFasting(
                  context,
                  ref,
                  snapshot.fastingPlan,
                  enabled: enabled,
                ),
              ),
              if (snapshot.fastingPlan != null)
                ListTile(
                  leading: const Icon(Icons.schedule_outlined),
                  title: const Text('Fastenfenster anpassen'),
                  subtitle: const Text(
                    'Nur zur eigenen Zeitplanung. Medikamentenpläne bleiben vorrangig.',
                  ),
                  onTap: () =>
                      _configureFasting(context, ref, snapshot.fastingPlan),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Optionales Vision-Modell',
            children: [
              ListTile(
                leading: const Icon(Icons.psychology_outlined),
                title: Text(
                  snapshot.externalAiEnabled
                      ? _isLocalVisionEndpoint(snapshot.externalAiEndpoint)
                            ? 'Lokale Bildanalyse aktiviert'
                            : 'Externe Bildanalyse aktiviert'
                      : 'Bildanalyse deaktiviert',
                ),
                subtitle: Text(
                  snapshot.externalAiEnabled
                      ? _isLocalVisionEndpoint(snapshot.externalAiEndpoint)
                            ? '${snapshot.externalAiModel} · privates Modell · kein API-Schlüssel'
                            : '${snapshot.externalAiModel} · Schlüssel nur im Gerätespeicher'
                      : 'Lokales OpenAI-kompatibles Vision-Modell oder eigener externer Anbieter.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _configureExternalAi(context, ref, snapshot),
              ),
              if (snapshot.hasExternalAiCredential)
                ListTile(
                  leading: const Icon(Icons.key_off_outlined),
                  title: const Text('KI-Schlüssel vom Gerät löschen'),
                  onTap: () => ref
                      .read(carePilotControllerProvider.notifier)
                      .clearExternalAiCredential(),
                ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(
                  'Das Foto selbst wird vom Vision-Modell ausgewertet; OCR dient nur als zusätzlicher Kontext. Vor jeder Analyse wird die Payload bestätigt. Profil, Medikamente und Gesundheitsdaten werden nie beigefügt. Ergebnisse bleiben unbestätigte Schätzungen.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Medikamentensicherheit',
            children: [
              ListTile(
                leading: Icon(
                  snapshot.safetyPackCurrent
                      ? Icons.verified_user_outlined
                      : Icons.gpp_maybe_outlined,
                ),
                title: Text(
                  snapshot.safetyPackCurrent
                      ? '${snapshot.safetyRuleCount} geprüfte Regeln aktiv'
                      : 'Keine aktuellen klinischen Regeln',
                ),
                subtitle: Text(
                  snapshot.safetyPackVersion == null
                      ? 'Ohne gültiges Paket bleibt jede Kombination „nicht zuverlässig beurteilbar“.'
                      : 'Fachliche Version ${snapshot.safetyPackVersion}',
                ),
              ),
              ListTile(
                enabled: snapshot.safetyPackVerifierConfigured,
                leading: const Icon(Icons.rule_folder_outlined),
                title: const Text('Signiertes Regelpaket importieren'),
                subtitle: Text(
                  snapshot.safetyPackVerifierConfigured
                      ? 'Signatur, Hash, Lizenzmetadaten und Gültigkeit werden vor dem atomaren Import geprüft.'
                      : 'Dieser Entwicklungsbuild enthält noch keinen gepinnten Anbieter-Schlüssel.',
                ),
                onTap: snapshot.safetyPackVerifierConfigured
                    ? () => _importSafetyPack(context, ref)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Lokale Erinnerungen',
            children: [
              ListTile(
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('Benachrichtigungen erlauben'),
                subtitle: const Text(
                  'Erinnerungen enthalten standardmäßig keine Medikamentennamen.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _requestNotifications(context, ref),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.water_drop_outlined),
                title: const Text('Tägliche Trinkerinnerung'),
                subtitle: Text(
                  'Optional und nur lokal um ${snapshot.waterReminderHour.toString().padLeft(2, '0')}:${snapshot.waterReminderMinute.toString().padLeft(2, '0')} Uhr.',
                ),
                value: snapshot.waterReminderEnabled,
                onChanged: (enabled) =>
                    _setWaterReminder(context, ref, snapshot, enabled: enabled),
              ),
              if (snapshot.waterReminderEnabled)
                ListTile(
                  leading: const Icon(Icons.schedule_outlined),
                  title: const Text('Zeit der Trinkerinnerung'),
                  trailing: Text(
                    '${snapshot.waterReminderHour.toString().padLeft(2, '0')}:${snapshot.waterReminderMinute.toString().padLeft(2, '0')}',
                  ),
                  onTap: () => _setWaterReminder(context, ref, snapshot),
                ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.restaurant_outlined),
                title: const Text('Tägliche Mahlzeiten-Dokumentation'),
                subtitle: Text(
                  'Optional und nur lokal um ${snapshot.mealLoggingReminderHour.toString().padLeft(2, '0')}:${snapshot.mealLoggingReminderMinute.toString().padLeft(2, '0')} Uhr. Die Benachrichtigung bleibt allgemein.',
                ),
                value: snapshot.mealLoggingReminderEnabled,
                onChanged: (enabled) => _setMealLoggingReminder(
                  context,
                  ref,
                  snapshot,
                  enabled: enabled,
                ),
              ),
              if (snapshot.mealLoggingReminderEnabled)
                ListTile(
                  leading: const Icon(Icons.schedule_outlined),
                  title: const Text('Zeit der Dokumentationserinnerung'),
                  trailing: Text(
                    '${snapshot.mealLoggingReminderHour.toString().padLeft(2, '0')}:${snapshot.mealLoggingReminderMinute.toString().padLeft(2, '0')}',
                  ),
                  onTap: () => _setMealLoggingReminder(context, ref, snapshot),
                ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.monitor_weight_outlined),
                title: const Text('Wöchentliche Wiege-Erinnerung'),
                subtitle: Text(
                  'Optional und nur lokal ${_weekdayLabel(snapshot.weighInReminderWeekday)} um ${snapshot.weighInReminderHour.toString().padLeft(2, '0')}:${snapshot.weighInReminderMinute.toString().padLeft(2, '0')} Uhr. Die Benachrichtigung bleibt allgemein.',
                ),
                value: snapshot.weighInReminderEnabled,
                onChanged: (enabled) => _setWeighInReminder(
                  context,
                  ref,
                  snapshot,
                  enabled: enabled,
                ),
              ),
              if (snapshot.weighInReminderEnabled)
                ListTile(
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: const Text('Zeitpunkt der Wiege-Erinnerung'),
                  trailing: Text(
                    '${_weekdayLabel(snapshot.weighInReminderWeekday)}, ${snapshot.weighInReminderHour.toString().padLeft(2, '0')}:${snapshot.weighInReminderMinute.toString().padLeft(2, '0')}',
                  ),
                  onTap: () => _setWeighInReminder(context, ref, snapshot),
                ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.inventory_2_outlined),
                title: Text(
                  AppLocalizations.of(context)!.medicationSupplyReminderTitle,
                ),
                subtitle: Text(
                  _hasActiveMedicationSupplyThreshold(snapshot)
                      ? AppLocalizations.of(
                          context,
                        )!.medicationSupplyReminderDetail
                      : AppLocalizations.of(
                          context,
                        )!.medicationSupplyReminderUnavailableDetail,
                ),
                value: snapshot.medicationSupplyReminderEnabled,
                onChanged:
                    _hasActiveMedicationSupplyThreshold(snapshot) ||
                        snapshot.medicationSupplyReminderEnabled
                    ? (enabled) =>
                          _setMedicationSupplyReminder(context, ref, enabled)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: AppLocalizations.of(context)!.reportShareSectionTitle,
            children: [
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(AppLocalizations.of(context)!.textReportShareTitle),
                subtitle: Text(
                  AppLocalizations.of(context)!.textReportShareSubtitle,
                ),
                onTap: () => _shareHealthReport(context, ref),
              ),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: Text(AppLocalizations.of(context)!.pdfReportShareTitle),
                subtitle: Text(
                  AppLocalizations.of(context)!.pdfReportShareSubtitle,
                ),
                onTap: () => _shareHealthReport(context, ref, asPdf: true),
              ),
              ListTile(
                leading: const Icon(Icons.table_view_outlined),
                title: Text(AppLocalizations.of(context)!.csvExportTitle),
                subtitle: Text(AppLocalizations.of(context)!.csvExportSubtitle),
                onTap: () => _shareCsvExport(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: AppLocalizations.of(context)!.backupSectionTitle,
            children: [
              ListTile(
                leading: const Icon(Icons.lock_clock_outlined),
                title: Text(AppLocalizations.of(context)!.backupExportTitle),
                subtitle: Text(
                  AppLocalizations.of(context)!.backupExportSubtitle,
                ),
                onTap: () => _export(context, ref),
              ),
              ListTile(
                leading: const Icon(Icons.settings_backup_restore),
                title: Text(AppLocalizations.of(context)!.backupImportTitle),
                subtitle: Text(
                  AppLocalizations.of(context)!.backupImportSubtitle,
                ),
                onTap: () => _import(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Datenkontrolle',
            children: [
              ListTile(
                leading: Icon(
                  Icons.delete_forever,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: const Text('Alle lokalen Daten löschen'),
                subtitle: const Text(
                  'Der Geräteschlüssel wird zuerst vernichtet. Dies kann nicht rückgängig gemacht werden.',
                ),
                onTap: () => _deleteAll(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Hinweise & Open Source',
            children: [
              ListTile(
                leading: const Icon(Icons.health_and_safety_outlined),
                title: const Text('Medizinische und Notfallgrenzen'),
                subtitle: const Text(
                  'Kein Medizinprodukt, keine Diagnose oder Behandlung und kein Notfalldienst.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showMedicalLimits(context),
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Datenschutz und Netzwerkzugriffe'),
                subtitle: const Text(
                  'Lokale Speicherung sowie optionale externe Übertragungen im Überblick.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showPrivacyInformation(context),
              ),
              ListTile(
                leading: const Icon(Icons.code),
                title: const Text('Open-Source-Lizenzen'),
                subtitle: const Text(
                  'CarePilot (Apache-2.0) und registrierte Paketlizenzen.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'CarePilot',
                  applicationVersion: '0.1.1',
                  applicationLegalese:
                      'Copyright 2026 Florian Zimmermeister\n'
                      'Bereitgestellt ohne Garantie im gesetzlich zulässigen Umfang.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Center(child: Text('CarePilot 0.1.1 · Vorabversion')),
        ],
      ),
    ),
  );

  Future<void> _showMedicalLimits(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Wichtige Sicherheitsgrenzen'),
      content: const SingleChildScrollView(
        child: Text(
          'CarePilot ist kein Medizinprodukt und diagnostiziert, behandelt, heilt oder verhindert keine Erkrankung. Die App ersetzt kein ärztliches, pharmazeutisches oder anderes qualifiziertes Fachpersonal. Angaben, Erinnerungen, Schätzungen und Empfehlungen können unvollständig, veraltet oder falsch sein.\n\n'
          'Beginne, beende, kombiniere, verschiebe oder ändere Medikamente, Nahrungsergänzungsmittel, Behandlungen oder Dosierungen niemals aufgrund von CarePilot. Ohne ein aktuelles, signiertes und fachlich gepflegtes Regelpaket ist die Medikamentensicherheit nicht zuverlässig beurteilbar; auch ein aktuelles Paket kann nicht alle individuellen Risiken abdecken.\n\n'
          'CarePilot ist kein Notfalldienst. Bei einem möglichen Notfall kontaktiere sofort den örtlichen Rettungsdienst (z. B. 112 in der EU) und warte nicht auf die App oder den Projektsupport.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Verstanden'),
        ),
      ],
    ),
  );

  Future<void> _showPrivacyInformation(BuildContext context) =>
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppLocalizations.of(context)!.settingsPrivacyTitle),
          content: SingleChildScrollView(
            child: Text(
              [
                AppLocalizations.of(context)!.settingsPrivacyLocalStorage,
                AppLocalizations.of(context)!.settingsPrivacyOptionalTransfers,
                AppLocalizations.of(context)!.sharePrivacyNotice,
                AppLocalizations.of(context)!.settingsPrivacyBuildNotice,
              ].join('\n\n'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(AppLocalizations.of(context)!.close),
            ),
          ],
        ),
      );

  Future<void> _requestNotifications(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final granted = await ref
        .read(carePilotControllerProvider.notifier)
        .requestReminderPermission();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            granted
                ? 'Benachrichtigungen erlaubt.'
                : 'Benachrichtigungen nicht erlaubt. Einnahmepläne funktionieren weiterhin lokal.',
          ),
        ),
      );
    }
  }

  Future<void> _setMedicationSupplyReminder(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final configured = await ref
        .read(carePilotControllerProvider.notifier)
        .configureMedicationSupplyReminder(enabled: enabled);
    if (enabled && !configured && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            )!.medicationSupplyReminderPermissionDenied,
          ),
        ),
      );
    }
  }

  Future<void> _setWaterReminder(
    BuildContext context,
    WidgetRef ref,
    AppSnapshot snapshot, {
    bool? enabled,
  }) async {
    final shouldEnable = enabled ?? snapshot.waterReminderEnabled;
    var time = TimeOfDay(
      hour: snapshot.waterReminderHour,
      minute: snapshot.waterReminderMinute,
    );
    if (enabled == null) {
      final picked = await showTimePicker(context: context, initialTime: time);
      if (picked == null) return;
      time = picked;
    }
    await ref
        .read(carePilotControllerProvider.notifier)
        .configureWaterReminder(
          enabled: shouldEnable,
          hour: time.hour,
          minute: time.minute,
        );
  }

  Future<void> _setMealLoggingReminder(
    BuildContext context,
    WidgetRef ref,
    AppSnapshot snapshot, {
    bool? enabled,
  }) async {
    final shouldEnable = enabled ?? snapshot.mealLoggingReminderEnabled;
    var time = TimeOfDay(
      hour: snapshot.mealLoggingReminderHour,
      minute: snapshot.mealLoggingReminderMinute,
    );
    if (enabled == null) {
      final picked = await showTimePicker(context: context, initialTime: time);
      if (picked == null) return;
      time = picked;
    }
    await ref
        .read(carePilotControllerProvider.notifier)
        .configureMealLoggingReminder(
          enabled: shouldEnable,
          hour: time.hour,
          minute: time.minute,
        );
  }

  Future<void> _setWeighInReminder(
    BuildContext context,
    WidgetRef ref,
    AppSnapshot snapshot, {
    bool? enabled,
  }) async {
    final shouldEnable = enabled ?? snapshot.weighInReminderEnabled;
    var weekday = snapshot.weighInReminderWeekday;
    var time = TimeOfDay(
      hour: snapshot.weighInReminderHour,
      minute: snapshot.weighInReminderMinute,
    );
    if (enabled == null) {
      final pickedWeekday = await _pickWeekday(context, weekday);
      if (pickedWeekday == null || !context.mounted) return;
      weekday = pickedWeekday;
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: time,
      );
      if (pickedTime == null) return;
      time = pickedTime;
    }
    await ref
        .read(carePilotControllerProvider.notifier)
        .configureWeighInReminder(
          enabled: shouldEnable,
          weekday: weekday,
          hour: time.hour,
          minute: time.minute,
        );
  }

  Future<int?> _pickWeekday(BuildContext context, int selected) =>
      showDialog<int>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Wochentag auswählen'),
          content: SizedBox(
            width: 360,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (
                  var weekday = DateTime.monday;
                  weekday <= DateTime.sunday;
                  weekday++
                )
                  ListTile(
                    leading: Icon(
                      weekday == selected
                          ? Icons.check_circle_outlined
                          : Icons.circle_outlined,
                    ),
                    title: Text(_weekdayLabel(weekday)),
                    onTap: () => Navigator.pop(context, weekday),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Abbrechen'),
            ),
          ],
        ),
      );

  static String _weekdayLabel(int weekday) => switch (weekday) {
    DateTime.monday => 'montags',
    DateTime.tuesday => 'dienstags',
    DateTime.wednesday => 'mittwochs',
    DateTime.thursday => 'donnerstags',
    DateTime.friday => 'freitags',
    DateTime.saturday => 'samstags',
    DateTime.sunday => 'sonntags',
    _ => 'unbekannter Tag',
  };

  static String _clock(FastingPlan plan) =>
      '${plan.startHour.toString().padLeft(2, '0')}:${plan.startMinute.toString().padLeft(2, '0')}';

  Future<void> _configureFasting(
    BuildContext context,
    WidgetRef ref,
    FastingPlan? current, {
    bool? enabled,
  }) async {
    if (enabled == false) {
      await ref
          .read(carePilotControllerProvider.notifier)
          .configureFastingPlan(null);
      return;
    }
    final result = await showDialog<FastingPlan>(
      context: context,
      builder: (_) => _FastingPlanDialog(
        initial:
            current ??
            const FastingPlan(
              enabled: true,
              startMinuteOfDay: 20 * 60,
              durationHours: 16,
            ),
      ),
    );
    if (result != null) {
      try {
        await ref
            .read(carePilotControllerProvider.notifier)
            .configureFastingPlan(result);
      } on ArgumentError {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Das Fastenfenster konnte nicht gespeichert werden.',
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _shareHealthReport(
    BuildContext context,
    WidgetRef ref, {
    bool asPdf = false,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 1, now.month, now.day),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(
        start: DateTime(now.year, now.month, now.day - 29),
        end: DateTime(now.year, now.month, now.day),
      ),
      helpText: l10n.reportDateRangeHelp,
    );
    if (range == null || !context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          asPdf
              ? l10n.pdfReportConfirmationTitle
              : l10n.textReportConfirmationTitle,
        ),
        content: Text(
          asPdf ? l10n.pdfReportShareConsent : l10n.textReportShareConsent,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.reportGenerateAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final endExclusive = DateTime(
        range.end.year,
        range.end.month,
        range.end.day + 1,
      );
      final report = await ref
          .read(carePilotControllerProvider.notifier)
          .buildRangeHealthReport(
            range.start,
            endExclusive,
            copy: healthReportCopy(l10n),
          );
      final bytes = asPdf
          ? await const PdfReportService().build(
              report,
              copy: PdfReportCopy(
                title: l10n.pdfReportDocumentTitle,
                subject: l10n.pdfReportDocumentSubject,
                unencryptedFileNotice: l10n.pdfReportUnencryptedFileNotice,
              ),
            )
          : utf8.encode(report);
      final directory = await getTemporaryDirectory();
      final file = File(
        path.join(
          directory.path,
          'carepilot-bericht-${DateTime.now().millisecondsSinceEpoch}.${asPdf ? 'pdf' : 'txt'}',
        ),
      );
      try {
        await file.writeAsBytes(bytes, flush: true);
        if (!context.mounted) return;
        final box = context.findRenderObject() as RenderBox?;
        await _shareCarePilotFiles(
          temporaryDirectory: directory,
          files: [
            XFile(
              file.path,
              mimeType: asPdf ? 'application/pdf' : 'text/plain',
            ),
          ],
          title: asPdf
              ? l10n.pdfReportShareFileTitle
              : l10n.textReportShareFileTitle,
          origin: box,
        );
      } finally {
        if (await file.exists()) await file.delete();
      }
    } on PdfReportUnsupportedCharacterException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.pdfReportUnsupportedCharacters)),
        );
      }
    } on ArgumentError {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.reportNoExportableContents)),
        );
      }
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.reportShareFailed)));
      }
    }
  }

  Future<void> _shareCsvExport(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final initialStart = DateTime(now.year, now.month, now.day - 29);
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(
        start: initialStart,
        end: DateTime(now.year, now.month, now.day),
      ),
      helpText: l10n.csvDateRangeHelp,
    );
    if (range == null || !context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.csvShareConfirmationTitle),
        content: Text(l10n.csvShareConsent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.csvGenerateAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final endExclusive = DateTime(
      range.end.year,
      range.end.month,
      range.end.day + 1,
    );
    final files = <File>[];
    try {
      final bundle = await ref
          .read(carePilotControllerProvider.notifier)
          .buildCsvExport(range.start, endExclusive);
      final directory = await getTemporaryDirectory();
      for (final entry in bundle.files.entries) {
        final file = File(path.join(directory.path, entry.key));
        files.add(file);
        await file.writeAsBytes(utf8.encode(entry.value), flush: true);
      }
      if (!context.mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await _shareCarePilotFiles(
        temporaryDirectory: directory,
        files: [
          for (final file in files) XFile(file.path, mimeType: 'text/csv'),
        ],
        title: l10n.csvShareFileTitle,
        origin: box,
      );
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.csvShareFailed)));
      }
    } finally {
      for (final file in files) {
        if (await file.exists()) await file.delete();
      }
    }
  }

  Future<void> _importSafetyPack(BuildContext context, WidgetRef ref) async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'CarePilot Regelpaket',
          extensions: ['carepilot-pack'],
        ),
      ],
    );
    if (file == null) return;
    if (await file.length() > DataPackVerifier.maximumPackBytes) {
      if (context.mounted) _showError(context);
      return;
    }
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .installSafetyPack(await file.readAsBytes());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Signiertes Regelpaket erfolgreich installiert.'),
          ),
        );
      }
    } on Object catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Regelpaket abgelehnt: Signatur, Inhalt, Lizenzmetadaten oder Gültigkeit prüfen.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _configureExternalAi(
    BuildContext context,
    WidgetRef ref,
    AppSnapshot snapshot,
  ) async {
    final endpoint = TextEditingController(text: snapshot.externalAiEndpoint);
    final model = TextEditingController(text: snapshot.externalAiModel);
    final key = TextEditingController();
    var enabled = snapshot.externalAiEnabled;
    final submitted = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final usesLocalModel = _isLocalVisionEndpoint(endpoint.text);
          return AlertDialog(
            title: const Text('Vision-Modell konfigurieren'),
            content: SizedBox(
              width: 560,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: enabled,
                      title: const Text('Pro-Anfrage-Modus aktivieren'),
                      onChanged: (value) =>
                          setDialogState(() => enabled = value),
                    ),
                    TextField(
                      controller: endpoint,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: const InputDecoration(
                        labelText:
                            'OpenAI-kompatibler Chat-Completions-Endpunkt',
                        hintText:
                            'http://192.168.1.10:11434/v1/chat/completions',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: model,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Bildfähiges Modell',
                        hintText: 'gemma3:4b',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: key,
                      enabled: !usesLocalModel,
                      obscureText: true,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: usesLocalModel
                            ? 'Kein API-Schlüssel für lokale Modelle'
                            : snapshot.hasExternalAiCredential
                            ? 'Neuer API-Schlüssel (optional)'
                            : 'API-Schlüssel',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      usesLocalModel
                          ? 'Lokale Adressen wie Ollama oder LM Studio dürfen HTTP verwenden. Bei einer Adresse auf einem anderen Gerät läuft das Foto über dein privates Netzwerk; HTTP ist dort nicht verschlüsselt.'
                          : 'Öffentliche Endpunkte müssen HTTPS verwenden und einen API-Schlüssel haben. CarePilot prüft weder Anbieter noch Datenaufbewahrung.',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Die KI liefert nur strukturierte, bearbeitbare Schätzungen und entscheidet nie über Medikamente oder Warnstufen.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Lokal speichern'),
              ),
            ],
          );
        },
      ),
    );
    if (submitted == true) {
      try {
        await ref
            .read(carePilotControllerProvider.notifier)
            .configureExternalAi(
              enabled: enabled,
              endpoint: endpoint.text,
              model: model.text,
              apiKey: key.text,
            );
      } on Object catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Konfiguration ungültig. Endpunkt, bildfähiges Modell und bei externen Anbietern den Schlüssel prüfen.',
              ),
            ),
          );
        }
      }
    }
    endpoint.dispose();
    model.dispose();
    key.dispose();
  }

  Future<void> _setAppLock(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    if (enabled) {
      final service = ref.read(appLockServiceProvider);
      if (!await service.isSupported()) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Auf diesem Gerät ist keine unterstützte Gerätesperre eingerichtet.',
              ),
            ),
          );
        }
        return;
      }
      if (!await service.authenticate()) return;
    }
    await ref
        .read(carePilotControllerProvider.notifier)
        .setAppLockEnabled(enabled);
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final passphrase = await _askPassphrase(context, confirm: true);
    if (passphrase == null || !context.mounted) return;
    try {
      final bytes = await ref.read(backupServiceProvider).export(passphrase);
      final directory = await getTemporaryDirectory();
      final file = File(
        path.join(
          directory.path,
          'carepilot-${DateTime.now().millisecondsSinceEpoch}.carepilot-backup',
        ),
      );
      try {
        await file.writeAsBytes(bytes, flush: true);
        if (!context.mounted) return;
        final box = context.findRenderObject() as RenderBox?;
        await _shareCarePilotFiles(
          temporaryDirectory: directory,
          files: [XFile(file.path, mimeType: 'application/octet-stream')],
          title: l10n.backupShareFileTitle,
          origin: box,
        );
      } finally {
        if (await file.exists()) await file.delete();
      }
    } on Object catch (_) {
      if (context.mounted) _showError(context);
    }
  }

  /// Clears only stale, known CarePilot copies before opening a new share sheet.
  /// CarePilot does not remove the active copy after initiating a share; the
  /// platform may remove prior temporary copies during a later share.
  Future<void> _shareCarePilotFiles({
    required Directory temporaryDirectory,
    required List<XFile> files,
    required String title,
    required RenderBox? origin,
  }) async {
    await _shareCacheCleanup.cleanStaleFiles(temporaryDirectory);
    await SharePlus.instance.share(
      ShareParams(
        files: files,
        title: title,
        sharePositionOrigin: origin == null
            ? null
            : origin.localToGlobal(Offset.zero) & origin.size,
      ),
    );
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: l10n.backupFilePickerLabel,
          extensions: const ['carepilot-backup'],
        ),
      ],
    );
    if (file == null || !context.mounted) return;
    if (await file.length() > BackupService.maximumBackupBytes) {
      if (context.mounted) {
        _showError(context);
      }
      return;
    }
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.backupImportConfirmationTitle),
        content: Text(l10n.backupImportConfirmationBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.backupImportConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final passphrase = await _askPassphrase(context);
    if (passphrase == null || !context.mounted) return;
    try {
      await ref
          .read(backupServiceProvider)
          .import(await file.readAsBytes(), passphrase);
      await ref
          .read(carePilotControllerProvider.notifier)
          .reconcileAfterImport();
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.backupImportSuccess)));
      }
    } on Object catch (_) {
      if (context.mounted) _showError(context);
    }
  }

  Future<void> _deleteAll(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Alle lokalen Daten löschen?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Dieser Vorgang vernichtet den lokalen Schlüssel und alle CarePilot-Daten. Tippe LÖSCHEN zur Bestätigung.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(labelText: 'Bestätigung'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, controller.text == 'LÖSCHEN'),
            child: const Text('Endgültig löschen'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (confirmed == true) {
      await ref.read(carePilotControllerProvider.notifier).resetAllData();
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  Future<String?> _askPassphrase(
    BuildContext context, {
    bool confirm = false,
  }) async {
    final first = TextEditingController();
    final second = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          confirm ? 'Backup-Passphrase festlegen' : 'Backup-Passphrase',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: first,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Mindestens 12 Zeichen',
              ),
            ),
            if (confirm) ...[
              const SizedBox(height: 12),
              TextField(
                controller: second,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Wiederholen'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () {
              if (first.text.length >= 12 &&
                  (!confirm || first.text == second.text)) {
                Navigator.pop(context, first.text);
              }
            },
            child: const Text('Weiter'),
          ),
        ],
      ),
    );
    first.dispose();
    second.dispose();
    return result;
  }

  void _showError(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Vorgang fehlgeschlagen. Bitte Datei, Passphrase und freien Speicher prüfen.',
        ),
      ),
    );
  }
}

class _FastingPlanDialog extends StatefulWidget {
  const _FastingPlanDialog({required this.initial});

  final FastingPlan initial;

  @override
  State<_FastingPlanDialog> createState() => _FastingPlanDialogState();
}

class _FastingPlanDialogState extends State<_FastingPlanDialog> {
  late TimeOfDay _start;
  late TextEditingController _duration;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start = TimeOfDay(
      hour: widget.initial.startHour,
      minute: widget.initial.startMinute,
    );
    _duration = TextEditingController(
      text: widget.initial.durationHours.toString(),
    );
  }

  @override
  void dispose() {
    _duration.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Fastenfenster planen'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Dies ist nur eine persönliche Zeitansicht. Fasten ist nicht für jede Person geeignet und CarePilot gibt keine Fastenempfehlung. Medikamente nie wegen dieses Fensters verschieben oder auslassen.',
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _pickStart,
            icon: const Icon(Icons.schedule_outlined),
            label: Text('Beginn: ${_start.format(context)}'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _duration,
            keyboardType: TextInputType.number,
            maxLength: 2,
            decoration: const InputDecoration(
              labelText: 'Fastendauer in Stunden',
              helperText: '12 bis 20 Stunden, z. B. 16 für 16:8',
            ),
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(onPressed: _save, child: const Text('Lokal speichern')),
    ],
  );

  Future<void> _pickStart() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _start,
    );
    if (selected != null && mounted) setState(() => _start = selected);
  }

  void _save() {
    final hours = int.tryParse(_duration.text);
    if (hours == null) {
      setState(() => _error = 'Bitte eine ganze Stundenzahl eingeben.');
      return;
    }
    final plan = FastingPlan(
      enabled: true,
      startMinuteOfDay: _start.hour * 60 + _start.minute,
      durationHours: hours,
    );
    try {
      plan.validate();
      Navigator.pop(context, plan);
    } on ArgumentError {
      setState(
        () => _error = 'Bitte eine Dauer zwischen 12 und 20 Stunden wählen.',
      );
    }
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      title: Text(title, style: Theme.of(context).textTheme.titleMedium),
      children: children,
    ),
  );
}

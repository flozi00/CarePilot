import '../domain/models.dart';

class HealthReportService {
  const HealthReportService();

  String build({
    required UserProfile profile,
    required WeeklyReport weeklyReport,
    required List<Medication> medications,
    required List<MedicationObservation> observations,
    required List<ManualWorkout> workouts,
    required List<LabResult> labResults,
    DateTime? generatedAt,
  }) {
    final now = (generatedAt ?? DateTime.now()).toLocal();
    final buffer = StringBuffer()
      ..writeln('CarePilot – lokal erzeugter Gesundheitsbericht')
      ..writeln('Erstellt: ${_dateTime(now)}')
      ..writeln()
      ..writeln(
        'Hinweis: Wellness-Dokumentation, keine Diagnose oder Therapieempfehlung. Werte und Zusammenhänge müssen fachlich geprüft werden.',
      )
      ..writeln()
      ..writeln('PROFIL')
      ..writeln('Ziel: ${_safe(profile.goal)}')
      ..writeln('Ernährungsform: ${_safe(profile.diet)}')
      ..writeln('Aktivitätsniveau: ${_safe(profile.activityLevel)}')
      ..writeln()
      ..writeln('LETZTE 7 TAGE')
      ..writeln(
        'Zeitraum: ${_date(weeklyReport.start)} bis ${_date(weeklyReport.end)}',
      )
      ..writeln(
        'Protein: ${weeklyReport.averageProtein.toStringAsFixed(1)} g/Tag',
      )
      ..writeln(
        'Ballaststoffe: ${weeklyReport.averageFiber.toStringAsFixed(1)} g/Tag',
      )
      ..writeln('Erfasste Mahlzeitentage: ${weeklyReport.mealDays}/7')
      ..writeln(
        'Dokumentierte Einnahme-Adhärenz: ${weeklyReport.adherenceAssessable ? "${weeklyReport.adherencePercent.toStringAsFixed(0)} %" : "nicht beurteilbar"}',
      );
    if (weeklyReport.limitations.isNotEmpty) {
      buffer.writeln('Einschränkungen:');
      for (final limitation in weeklyReport.limitations) {
        buffer.writeln('- ${_safe(limitation)}');
      }
    }

    buffer
      ..writeln()
      ..writeln('MEDIKAMENTE UND SUPPLEMENTE');
    if (medications.isEmpty) {
      buffer.writeln('Keine Einträge.');
    } else {
      for (final medication in medications.take(100)) {
        final ingredients = medication.ingredients
            .map(
              (value) =>
                  '${_safe(value.name)} ${value.amount} ${_safe(value.unit)}',
            )
            .join(', ');
        buffer.writeln(
          '- ${_safe(medication.name)}: $ingredients; Plan ${medication.scheduleLabel}',
        );
      }
    }

    buffer
      ..writeln()
      ..writeln('DOKUMENTIERTE BEOBACHTUNGEN');
    if (observations.isEmpty) {
      buffer.writeln('Keine Einträge.');
    } else {
      for (final observation in observations.take(100)) {
        buffer.writeln(
          '- ${_dateTime(observation.recordedAt)}; Belastung ${observation.severity}/5: ${_safe(observation.text)} (keine Kausalitätsaussage)',
        );
      }
    }

    buffer
      ..writeln()
      ..writeln('MANUELLE WORKOUTS, LETZTE 14 TAGE');
    if (workouts.isEmpty) {
      buffer.writeln('Keine Einträge.');
    } else {
      for (final workout in workouts.take(100)) {
        buffer.writeln(
          '- ${_dateTime(workout.startedAt)}; ${workout.type.name}; ${workout.durationMinutes} Min.; RPE ${workout.perceivedExertion}/10',
        );
      }
    }

    buffer
      ..writeln()
      ..writeln('MANUELL ÜBERTRAGENE LABORWERTE');
    if (labResults.isEmpty) {
      buffer.writeln('Keine Einträge.');
    } else {
      for (final result in labResults.take(250)) {
        final range =
            result.referenceMinimum == null && result.referenceMaximum == null
            ? 'kein Laborbereich erfasst'
            : 'Laborbereich ${result.referenceMinimum ?? "–∞"}–${result.referenceMaximum ?? "∞"} ${_safe(result.unit)}';
        buffer.writeln(
          '- ${_date(result.collectedAt)}; ${_safe(result.testName)}: ${result.value} ${_safe(result.unit)}; $range; Quelle ${_safe(result.source)}',
        );
      }
    }

    buffer
      ..writeln()
      ..writeln(
        'Dieser Bericht wurde bewusst als unverschlüsselter Text für eine vom Nutzer gestartete Weitergabe erzeugt.',
      );
    return buffer.toString();
  }

  String _safe(String value) => value
      .replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  String _date(DateTime value) {
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}.${local.month.toString().padLeft(2, '0')}.${local.year}';
  }

  String _dateTime(DateTime value) =>
      '${_date(value)} ${value.toLocal().hour.toString().padLeft(2, '0')}:${value.toLocal().minute.toString().padLeft(2, '0')}';
}

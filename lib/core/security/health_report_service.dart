import '../domain/models.dart';

class HealthReportService {
  const HealthReportService();

  /// Builds a user-selected local report. It reports only recorded facts and
  /// data gaps; it does not infer causes, diagnose, or make treatment advice.
  String buildRange({
    required UserProfile profile,
    required DateTime start,
    required DateTime endExclusive,
    required NutritionSummary nutrition,
    required List<Meal> meals,
    required List<Medication> medications,
    required List<MedicationObservation> observations,
    required List<ManualWorkout> workouts,
    required List<LabResult> labResults,
    List<BodyMeasurement> bodyMeasurements = const [],
    DateTime? generatedAt,
  }) {
    final localStart = _dayStart(start);
    final localEnd = _dayStart(endExclusive);
    final dayCount = localEnd.difference(localStart).inDays;
    if (dayCount < 1 || dayCount > 366) {
      throw ArgumentError('Report range must be between 1 and 366 days');
    }
    final now = (generatedAt ?? DateTime.now()).toLocal();
    final mealDays = meals
        .map((meal) => _dayStart(meal.eatenAt))
        .toSet()
        .length;
    final bySlot = <String, int>{};
    final byWeekday = <int, int>{};
    for (final meal in meals) {
      final slot = _slotLabel(meal.slot);
      bySlot.update(slot, (count) => count + 1, ifAbsent: () => 1);
      byWeekday.update(
        meal.eatenAt.weekday,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final buffer = StringBuffer()
      ..writeln('CarePilot – lokal erzeugter Zeitraumbericht')
      ..writeln('Erstellt: ${_dateTime(now)}')
      ..writeln(
        'Zeitraum: ${_date(localStart)} bis ${_date(_dayOffset(localEnd, -1))}',
      )
      ..writeln()
      ..writeln(
        'Hinweis: Wellness-Dokumentation, keine Diagnose oder Therapieempfehlung. Werte und Zusammenhänge müssen fachlich geprüft werden.',
      )
      ..writeln()
      ..writeln('PROFIL')
      ..writeln('Ziel: ${_safe(profile.goal)}')
      ..writeln('Ernährungsform: ${_safe(profile.diet)}')
      ..writeln()
      ..writeln('ERNÄHRUNG IM ZEITRAUM')
      ..writeln('Bestätigte Mahlzeiten: ${meals.length}')
      ..writeln('Tage mit Mahlzeitendokumentation: $mealDays/$dayCount')
      ..writeln(
        'Durchschnitt Protein: ${(nutrition.proteinG / dayCount).toStringAsFixed(1)} g/Tag',
      )
      ..writeln(
        'Durchschnitt Ballaststoffe: ${(nutrition.fiberG / dayCount).toStringAsFixed(1)} g/Tag',
      );
    if (profile.caloriesVisible) {
      buffer.writeln(
        'Durchschnitt Energie: ${(nutrition.energyKcal / dayCount).toStringAsFixed(0)} kcal/Tag',
      );
    }
    _writeCounts(buffer, 'Mahlzeiten nach Slot', bySlot);
    _writeCounts(buffer, 'Mahlzeiten nach Wochentag', {
      for (final entry in byWeekday.entries) _weekday(entry.key): entry.value,
    });
    if (nutrition.estimatedItems > 0) {
      buffer.writeln(
        'Einschränkung: ${nutrition.estimatedItems} Lebensmittelwerte wurden als geschätzt markiert.',
      );
    }

    _writeMedications(buffer, medications);
    _writeObservations(buffer, observations);
    _writeWorkouts(buffer, workouts, title: 'MANUELLE WORKOUTS IM ZEITRAUM');
    _writeLabs(buffer, labResults);
    _writeBodyMeasurements(buffer, bodyMeasurements);
    buffer
      ..writeln()
      ..writeln(
        'Dieser Bericht wurde bewusst als unverschlüsselter Text für eine vom Nutzer gestartete Weitergabe erzeugt.',
      );
    return buffer.toString();
  }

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

  DateTime _dayStart(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  DateTime _dayOffset(DateTime day, int offset) =>
      DateTime(day.year, day.month, day.day + offset);

  String _slotLabel(MealSlot? slot) => switch (slot) {
    MealSlot.breakfast => 'Frühstück',
    MealSlot.lunch => 'Mittagessen',
    MealSlot.dinner => 'Abendessen',
    MealSlot.snacks => 'Snacks',
    MealSlot.other => 'Sonstiges',
    null => 'Ohne Slot',
  };

  String _weekday(int value) => switch (value) {
    DateTime.monday => 'Montag',
    DateTime.tuesday => 'Dienstag',
    DateTime.wednesday => 'Mittwoch',
    DateTime.thursday => 'Donnerstag',
    DateTime.friday => 'Freitag',
    DateTime.saturday => 'Samstag',
    _ => 'Sonntag',
  };

  void _writeCounts(
    StringBuffer buffer,
    String title,
    Map<String, int> values,
  ) {
    buffer.writeln(title.toUpperCase());
    if (values.isEmpty) {
      buffer.writeln('Keine Einträge.');
      return;
    }
    for (final entry
        in values.entries.toList()..sort((a, b) => a.key.compareTo(b.key))) {
      buffer.writeln('- ${_safe(entry.key)}: ${entry.value}');
    }
  }

  void _writeMedications(StringBuffer buffer, List<Medication> medications) {
    buffer
      ..writeln()
      ..writeln('MEDIKAMENTE UND SUPPLEMENTE');
    if (medications.isEmpty) {
      buffer.writeln('Keine Einträge.');
      return;
    }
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

  void _writeObservations(
    StringBuffer buffer,
    List<MedicationObservation> observations,
  ) {
    buffer
      ..writeln()
      ..writeln('DOKUMENTIERTE BEOBACHTUNGEN IM ZEITRAUM');
    if (observations.isEmpty) {
      buffer.writeln('Keine Einträge.');
      return;
    }
    for (final observation in observations.take(100)) {
      buffer.writeln(
        '- ${_dateTime(observation.recordedAt)}; Belastung ${observation.severity}/5: ${_safe(observation.text)} (keine Kausalitätsaussage)',
      );
    }
  }

  void _writeWorkouts(
    StringBuffer buffer,
    List<ManualWorkout> workouts, {
    required String title,
  }) {
    buffer
      ..writeln()
      ..writeln(title);
    if (workouts.isEmpty) {
      buffer.writeln('Keine Einträge.');
      return;
    }
    for (final workout in workouts.take(100)) {
      buffer.writeln(
        '- ${_dateTime(workout.startedAt)}; ${workout.type.name}; ${workout.durationMinutes} Min.; RPE ${workout.perceivedExertion}/10',
      );
    }
  }

  void _writeLabs(StringBuffer buffer, List<LabResult> labResults) {
    buffer
      ..writeln()
      ..writeln('MANUELL ÜBERTRAGENE LABORWERTE IM ZEITRAUM');
    if (labResults.isEmpty) {
      buffer.writeln('Keine Einträge.');
      return;
    }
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

  void _writeBodyMeasurements(
    StringBuffer buffer,
    List<BodyMeasurement> measurements,
  ) {
    buffer
      ..writeln()
      ..writeln('KÖRPERMESSUNGEN IM ZEITRAUM');
    if (measurements.isEmpty) {
      buffer.writeln('Keine Einträge.');
      return;
    }
    for (final measurement in measurements.take(250)) {
      buffer.writeln(
        '- ${_date(measurement.recordedAt)}; ${measurement.type.label}: ${measurement.centimeters.toStringAsFixed(1)} cm',
      );
    }
  }
}

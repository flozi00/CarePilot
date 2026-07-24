import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// SQLCipher has no FFI database factory in this project's dev dependencies.
/// Keep the v24/v25 migration ordering and fail-closed trigger invariants
/// explicit here until a device-level SQLCipher migration suite is available.
void main() {
  final source = File(
    'lib/core/storage/carepilot_database.dart',
  ).readAsStringSync();

  test(
    'v24 binds every combined label all-clear to an attestation fingerprint',
    () {
      final v23Migration = _section(
        source,
        'final _v23ShoppingGuardMigration',
        '/// Version 24 makes the same-package confirmation',
      );
      final v24Migration = _section(
        source,
        'final _v24ShoppingGuardMigration',
        '/// Version 25 preserves the non-identifying reason',
      );
      final v24Upgrade = _section(
        source,
        'if (oldVersion < 24) {',
        '          },\n        ),',
      );
      final triggers = _section(
        source,
        'const _v22ShoppingGuardTriggers',
        'const _v2Tables',
      );

      expect(source, contains('static const schemaVersion = 26;'));
      expect(
        source,
        contains("column: 'combined_capture_attestation_fingerprint'"),
      );
      expect(v23Migration, contains('["nonPortableCaptureAttestation"]'));
      expect(v23Migration, isNot(contains('..._v22ShoppingGuardTriggers')));
      expect(
        v23Migration,
        isNot(contains('combined_capture_attestation_fingerprint')),
      );
      expect(v24Migration, contains('["nonPortableCaptureAttestation"]'));
      expect(
        v24Migration,
        contains('combined_capture_attestation_fingerprint = NULL'),
      );
      expect(v24Migration, contains('..._v22ShoppingGuardTriggers'));
      expect(
        v24Upgrade.indexOf(
          "column: 'combined_capture_attestation_fingerprint'",
        ),
        lessThan(
          v24Upgrade.indexOf(
            'for (final statement in _v24ShoppingGuardMigration)',
          ),
        ),
      );
      expect(
        triggers,
        contains(
          "NEW.combined_capture_binding IS 'userAttestedSamePackage' AND\n"
          '          NEW.combined_capture_attestation_fingerprint IS NOT NULL',
        ),
      );
      expect(
        triggers,
        contains('NEW.combined_capture_attestation_fingerprint IS NULL'),
      );
    },
  );

  test('v25 persists only a bounded unsupported-profile history snapshot', () {
    final v25Migration = _section(
      source,
      'const _v25ShoppingGuardMigration',
      '/// Version 22 introduced source provenance',
    );
    final v25Upgrade = _section(
      source,
      'if (oldVersion < 25) {',
      '          },\n        ),',
    );
    final triggers = _section(
      source,
      'const _v25ShoppingGuardTriggers',
      '/// Version 22 introduced source provenance',
    );

    expect(v25Upgrade, contains("column: 'unsupported_eating_profile'"));
    expect(
      v25Upgrade,
      contains(
        'INTEGER NOT NULL DEFAULT 0 CHECK (unsupported_eating_profile IN (0, 1))',
      ),
    );
    expect(
      v25Migration,
      contains('shopping_guard_scans_validate_unsupported_eating_profile'),
    );
    expect(triggers, contains("NEW.verdict IS NOT 'unclear'"));
    expect(triggers, contains("NEW.verdict IS NOT 'conflict'"));
  });
}

String _section(String source, String startMarker, String endMarker) {
  final start = source.indexOf(startMarker);
  final end = source.indexOf(endMarker, start);
  if (start < 0 || end < 0 || end <= start) {
    throw StateError('Shopping Guard schema section is missing');
  }
  return source.substring(start, end);
}

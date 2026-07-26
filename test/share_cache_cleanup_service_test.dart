import 'dart:io';

import 'package:carepilot/core/security/share_cache_cleanup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

void main() {
  const service = CarePilotShareCacheCleanupService();

  test('recognizes only exact Capi and supported legacy filenames', () {
    expect(service.ownsFileName('capi-summary-123.pdf'), isTrue);
    expect(service.ownsFileName('capi-summary-123.txt'), isTrue);
    expect(service.ownsFileName('capi-123.capi-backup'), isTrue);
    expect(service.ownsFileName('capi_meals.csv'), isTrue);
    expect(service.ownsFileName('capi_quick_nutrition.csv'), isTrue);
    expect(service.ownsFileName('capi_weight.csv'), isTrue);
    expect(service.ownsFileName('capi_labs.csv'), isTrue);
    expect(service.ownsFileName('capi_body_measurements.csv'), isTrue);
    expect(service.ownsFileName('capi_cycle.csv'), isTrue);

    // Upgrades still clean stale pre-rebrand copies from the platform cache.
    expect(service.ownsFileName('carepilot-bericht-123.pdf'), isTrue);
    expect(service.ownsFileName('carepilot-123.carepilot-backup'), isTrue);
    expect(service.ownsFileName('carepilot_meals.csv'), isTrue);

    expect(service.ownsFileName('report.pdf'), isFalse);
    expect(service.ownsFileName('capi-summary-current.pdf'), isFalse);
    expect(service.ownsFileName('../capi-summary-123.pdf'), isFalse);
    expect(service.ownsFileName('capi_meals.csv.bak'), isFalse);
    expect(service.ownsFileName('capi_quick_nutrition.csv.bak'), isFalse);
  });

  test('removes only matching direct files from the SharePlus cache', () async {
    final root = await Directory.systemTemp.createTemp(
      'capi-share-cache-test-',
    );
    addTearDown(() => root.delete(recursive: true));
    final shareCache = Directory(path.join(root.path, 'share_plus'));
    await shareCache.create();
    final known = File(path.join(shareCache.path, 'capi-summary-123.pdf'));
    final backup = File(path.join(shareCache.path, 'capi-123.capi-backup'));
    final quickNutrition = File(
      path.join(shareCache.path, 'capi_quick_nutrition.csv'),
    );
    final unrelated = File(path.join(shareCache.path, 'unrelated.pdf'));
    final sourceFile = File(path.join(root.path, 'capi-summary-123.pdf'));
    final nested = Directory(path.join(shareCache.path, 'nested'));
    await known.writeAsString('sensitive');
    await backup.writeAsString('encrypted');
    await quickNutrition.writeAsString('nutrition totals');
    await unrelated.writeAsString('keep');
    await sourceFile.writeAsString('keep');
    await nested.create();
    final nestedFile = File(path.join(nested.path, 'capi-summary-123.pdf'));
    await nestedFile.writeAsString('keep');

    final deleted = await service.cleanStaleFiles(root);

    expect(deleted, 3);
    expect(await known.exists(), isFalse);
    expect(await backup.exists(), isFalse);
    expect(await quickNutrition.exists(), isFalse);
    expect(await unrelated.exists(), isTrue);
    expect(await sourceFile.exists(), isTrue);
    expect(await nestedFile.exists(), isTrue);
  });
}

import 'dart:io';

import 'package:carepilot/core/security/share_cache_cleanup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

void main() {
  const service = CarePilotShareCacheCleanupService();

  test('recognizes only exact CarePilot share-cache filenames', () {
    expect(service.ownsFileName('carepilot-bericht-123.pdf'), isTrue);
    expect(service.ownsFileName('carepilot-bericht-123.txt'), isTrue);
    expect(service.ownsFileName('carepilot-123.carepilot-backup'), isTrue);
    expect(service.ownsFileName('carepilot_meals.csv'), isTrue);
    expect(service.ownsFileName('carepilot_weight.csv'), isTrue);
    expect(service.ownsFileName('carepilot_labs.csv'), isTrue);
    expect(service.ownsFileName('carepilot_body_measurements.csv'), isTrue);

    expect(service.ownsFileName('report.pdf'), isFalse);
    expect(service.ownsFileName('carepilot-bericht-current.pdf'), isFalse);
    expect(service.ownsFileName('../carepilot-bericht-123.pdf'), isFalse);
    expect(service.ownsFileName('carepilot_meals.csv.bak'), isFalse);
  });

  test('removes only matching direct files from the SharePlus cache', () async {
    final root = await Directory.systemTemp.createTemp(
      'carepilot-share-cache-test-',
    );
    addTearDown(() => root.delete(recursive: true));
    final shareCache = Directory(path.join(root.path, 'share_plus'));
    await shareCache.create();
    final known = File(path.join(shareCache.path, 'carepilot-bericht-123.pdf'));
    final backup = File(
      path.join(shareCache.path, 'carepilot-123.carepilot-backup'),
    );
    final unrelated = File(path.join(shareCache.path, 'unrelated.pdf'));
    final sourceFile = File(path.join(root.path, 'carepilot-bericht-123.pdf'));
    final nested = Directory(path.join(shareCache.path, 'nested'));
    await known.writeAsString('sensitive');
    await backup.writeAsString('encrypted');
    await unrelated.writeAsString('keep');
    await sourceFile.writeAsString('keep');
    await nested.create();
    final nestedFile = File(
      path.join(nested.path, 'carepilot-bericht-123.pdf'),
    );
    await nestedFile.writeAsString('keep');

    final deleted = await service.cleanStaleFiles(root);

    expect(deleted, 2);
    expect(await known.exists(), isFalse);
    expect(await backup.exists(), isFalse);
    expect(await unrelated.exists(), isTrue);
    expect(await sourceFile.exists(), isTrue);
    expect(await nestedFile.exists(), isTrue);
  });
}

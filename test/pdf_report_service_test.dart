import 'dart:convert';

import 'package:carepilot/core/security/pdf_report_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = PdfReportService();

  test('builds a structurally valid local PDF', () async {
    final bytes = await service.build(
      'CarePilot - lokal erzeugter Zeitraumbericht\n\nMüsli (PDF) \\ %, keine Diagnose.',
    );
    final document = latin1.decode(bytes, allowInvalid: true);

    expect(bytes.take(5), orderedEquals(const [0x25, 0x50, 0x44, 0x46, 0x2d]));
    expect(document, contains('%%EOF'));
    expect(document, isNot(contains('/Encrypt')));
    expect(bytes.length, greaterThan(500));
  });

  test('normalizes permitted layout whitespace without changing text', () {
    expect(
      service.normalizedLines('Start\tmit\r\nZeile (PDF) \\ %').join('\n'),
      'Start mit\nZeile (PDF) \\ %',
    );
  });

  test('rejects hostile control and directional characters', () async {
    await expectLater(
      service.build('Start\u0000 Ende'),
      throwsA(
        isA<PdfReportUnsupportedCharacterException>().having(
          (error) => error.codePoint,
          'code point',
          0,
        ),
      ),
    );
    await expectLater(
      service.build('Start\u202e Ende'),
      throwsA(
        isA<PdfReportUnsupportedCharacterException>().having(
          (error) => error.codePoint,
          'code point',
          0x202e,
        ),
      ),
    );
  });

  test('rejects empty and oversized reports before PDF generation', () {
    expect(() => service.normalizedLines('   \t  '), throwsArgumentError);
    expect(
      () => service.normalizedLines(
        'x' * (PdfReportService.maxInputCharacters + 1),
      ),
      throwsArgumentError,
    );
    expect(
      () => service.normalizedLines(
        List<String>.filled(
          PdfReportService.maxOutputLines + 1,
          'x',
        ).join('\n'),
      ),
      throwsArgumentError,
    );
  });

  test(
    'rejects unsupported Unicode rather than changing health data',
    () async {
      await expectLater(
        service.build('Laborwert ✓'),
        throwsA(
          isA<PdfReportUnsupportedCharacterException>().having(
            (error) => error.codePoint,
            'code point',
            0x2713,
          ),
        ),
      );
    },
  );
}

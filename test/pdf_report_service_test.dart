import 'dart:convert';

import 'package:carepilot/core/security/pdf_report_service.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart' show Locale;

void main() {
  const service = PdfReportService();
  const germanCopy = PdfReportCopy(
    title: 'CarePilot Gesundheitsbericht',
    subject: 'Lokal erzeugter Gesundheitsbericht',
    unencryptedFileNotice: 'Unverschlüsselte Datei: Nur bewusst teilen.',
  );
  const englishCopy = PdfReportCopy(
    title: 'CarePilot health report',
    subject: 'Locally generated health report',
    unencryptedFileNotice: 'Unencrypted file: Share only deliberately.',
  );

  test('builds a structurally valid local PDF', () async {
    final bytes = await service.build(
      'CarePilot - lokal erzeugter Zeitraumbericht\n\nMüsli (PDF) \\ %, keine Diagnose.',
      copy: germanCopy,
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
      service.build('Start\u0000 Ende', copy: germanCopy),
      throwsA(
        isA<PdfReportUnsupportedCharacterException>().having(
          (error) => error.codePoint,
          'code point',
          0,
        ),
      ),
    );
    await expectLater(
      service.build('Start\u202e Ende', copy: germanCopy),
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
        service.build('Laborwert ✓', copy: germanCopy),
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

  test('accepts localized German and English PDF copy', () async {
    final german = await service.build('Lokaler Bericht', copy: germanCopy);
    final english = await service.build('Local report', copy: englishCopy);

    expect(german.take(5), orderedEquals(const [0x25, 0x50, 0x44, 0x46, 0x2d]));
    expect(
      english.take(5),
      orderedEquals(const [0x25, 0x50, 0x44, 0x46, 0x2d]),
    );
    expect(german, isNot(orderedEquals(english)));
  });

  test(
    'application DE and EN PDF labels are accepted without data loss',
    () async {
      for (final locale in const [Locale('de'), Locale('en')]) {
        final l10n = await AppLocalizations.delegate.load(locale);
        final bytes = await service.build(
          'Local report',
          copy: PdfReportCopy(
            title: l10n.pdfReportDocumentTitle,
            subject: l10n.pdfReportDocumentSubject,
            unencryptedFileNotice: l10n.pdfReportUnencryptedFileNotice,
          ),
        );

        expect(
          bytes.take(5),
          orderedEquals(const [0x25, 0x50, 0x44, 0x46, 0x2d]),
        );
      }
    },
  );

  test('rejects unsafe or unsupported localized PDF copy', () async {
    await expectLater(
      service.build(
        'Valid report',
        copy: const PdfReportCopy(
          title: 'CarePilot health report',
          subject: 'Valid subject',
          unencryptedFileNotice: 'Share \u202e carefully.',
        ),
      ),
      throwsA(
        isA<PdfReportUnsupportedCharacterException>().having(
          (error) => error.codePoint,
          'code point',
          0x202e,
        ),
      ),
    );
    await expectLater(
      service.build(
        'Valid report',
        copy: const PdfReportCopy(
          title: 'CarePilot ✓',
          subject: 'Valid subject',
          unencryptedFileNotice: 'Share carefully.',
        ),
      ),
      throwsA(
        isA<PdfReportUnsupportedCharacterException>().having(
          (error) => error.codePoint,
          'code point',
          0x2713,
        ),
      ),
    );
  });
}

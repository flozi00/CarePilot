import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Localized document copy supplied by the presentation layer.
///
/// The PDF service deliberately remains independent of Flutter localization.
/// Values are validated with the same lossless Latin-1 and control-character
/// policy as the report before they reach the built-in PDF font.
class PdfReportCopy {
  const PdfReportCopy({
    required this.title,
    required this.subject,
    required this.unencryptedFileNotice,
  });

  final String title;
  final String subject;
  final String unencryptedFileNotice;
}

/// Creates an unencrypted PDF from an already-built local health report.
///
/// The report text is bounded and normalized before it reaches the PDF engine.
/// This keeps user-controlled text from creating unbounded documents or layout
/// failures. The built-in PDF font supports only Latin-1; unsupported data is
/// rejected explicitly rather than being changed.
class PdfReportService {
  const PdfReportService();

  static const int maxInputCharacters = 40000;
  static const int maxOutputLines = 2000;
  static const int maxCopyCharacters = 1000;
  static const int _maxCopyLines = 32;
  static const int _maxLineCharacters = 48;

  /// Builds a PDF entirely in memory. It neither reads nor writes files and
  /// never sends report content over the network.
  Future<Uint8List> build(String report, {required PdfReportCopy copy}) async {
    final lines = normalizedLines(report);
    final title = _singleLine(copy.title, 'copy.title');
    final subject = _singleLine(copy.subject, 'copy.subject');
    final unencryptedFileNotice = _normalizedCopyLines(
      copy.unencryptedFileNotice,
      'copy.unencryptedFileNotice',
    );
    final document = pw.Document(
      title: title,
      author: 'CarePilot',
      creator: 'CarePilot',
      subject: subject,
      compress: true,
    );
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        maxPages: 64,
        build: (_) => [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          for (final line in unencryptedFileNotice)
            pw.Text(
              line.isEmpty ? ' ' : line,
              style: const pw.TextStyle(fontSize: 8),
            ),
          pw.SizedBox(height: 12),
          for (final line in lines)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2),
              child: pw.Text(
                line.isEmpty ? ' ' : line,
                style: const pw.TextStyle(fontSize: 9),
              ),
            ),
        ],
      ),
    );
    return document.save();
  }

  /// Returns bounded, printable lines for the built-in PDF font.
  ///
  /// Newlines and tabs are normalized for layout. The built-in PDF font can
  /// represent only Latin-1; all other health data, control characters, and
  /// directional formatting are rejected rather than silently changed. Long
  /// unbroken input is chunked to keep layout work bounded as well.
  List<String> normalizedLines(String report) {
    if (report.length > maxInputCharacters) {
      throw ArgumentError.value(
        report.length,
        'report.length',
        'A report may contain at most $maxInputCharacters characters.',
      );
    }
    final normalized = StringBuffer();
    var previousWasCarriageReturn = false;
    for (final codePoint in report.runes) {
      if (codePoint == 0x0a && previousWasCarriageReturn) {
        previousWasCarriageReturn = false;
        continue;
      }
      previousWasCarriageReturn = codePoint == 0x0d;
      if (codePoint == 0x0d) {
        normalized.write('\n');
      } else if (codePoint == 0x0a) {
        normalized.write('\n');
      } else if (codePoint == 0x09) {
        normalized.write(' ');
      } else if (_isUnsupportedControlCodePoint(codePoint)) {
        throw PdfReportUnsupportedCharacterException(codePoint);
      } else if (codePoint >= 0x20 && codePoint <= 0xff) {
        normalized.writeCharCode(codePoint);
      } else {
        throw PdfReportUnsupportedCharacterException(codePoint);
      }
    }
    final text = normalized.toString().trim();
    if (text.isEmpty) {
      throw ArgumentError('A report must not be empty.');
    }
    final lines = <String>[];
    for (final line in text.split('\n')) {
      for (final chunk in _chunkLine(line)) {
        lines.add(chunk);
        if (lines.length > maxOutputLines) {
          throw ArgumentError(
            'A report may contain at most $maxOutputLines rendered lines.',
          );
        }
      }
    }
    return lines;
  }

  List<String> _normalizedCopyLines(String value, String name) {
    if (value.length > maxCopyCharacters) {
      throw ArgumentError.value(
        value.length,
        name,
        'PDF copy may contain at most $maxCopyCharacters characters.',
      );
    }
    final lines = normalizedLines(value);
    if (lines.length > _maxCopyLines) {
      throw ArgumentError.value(
        lines.length,
        name,
        'PDF copy may contain at most $_maxCopyLines rendered lines.',
      );
    }
    return lines;
  }

  String _singleLine(String value, String name) =>
      _normalizedCopyLines(value, name).join(' ');

  static bool _isUnsupportedControlCodePoint(int codePoint) =>
      (codePoint >= 0 && codePoint < 0x20) ||
      (codePoint >= 0x7f && codePoint <= 0x9f) ||
      (codePoint >= 0x200e && codePoint <= 0x200f) ||
      (codePoint >= 0x202a && codePoint <= 0x202e) ||
      (codePoint >= 0x2066 && codePoint <= 0x2069);

  Iterable<String> _chunkLine(String line) sync* {
    if (line.isEmpty) {
      yield '';
      return;
    }
    for (var start = 0; start < line.length; start += _maxLineCharacters) {
      final candidateEnd = start + _maxLineCharacters;
      final end = candidateEnd > line.length ? line.length : candidateEnd;
      yield line.substring(start, end);
    }
  }
}

/// Signals that the local built-in font cannot represent report content without
/// data loss. The code point is retained for diagnostics without exposing the
/// surrounding health text.
class PdfReportUnsupportedCharacterException implements Exception {
  const PdfReportUnsupportedCharacterException(this.codePoint);

  final int codePoint;

  @override
  String toString() =>
      'PdfReportUnsupportedCharacterException(U+${codePoint.toRadixString(16).toUpperCase()})';
}

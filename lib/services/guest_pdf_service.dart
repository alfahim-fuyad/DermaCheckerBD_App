/// Guest Mode PDF report — generated ENTIRELY on the device with the pure
/// Dart `pdf` package and saved to the OS temporary directory.
///
/// Why client-side: guest analyses are never saved on the server (no
/// record, no image), so the logged-in `/api/predictions/<ref>/pdf/`
/// endpoint cannot produce a report for them. Building the PDF locally
/// keeps Guest Mode honest: the file is a temporary download in the truest
/// sense — it exists only in the device temp dir, is not synced anywhere,
/// and disappears when the OS clears the cache (or the app is uninstalled).
///
/// Report text is fixed English (the report labels are technical copy and
/// the Dart `pdf` package has no complex-script shaping for Bangla); the
/// in-app UI itself remains fully bilingual via AppI18n.
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/constants/app_constants.dart';
import '../models/prediction_models.dart';
import '../core/utils/formatters.dart';

class GuestPdfService {
  GuestPdfService._();

  /// Builds the temporary guest report and returns the local file path.
  ///
  /// [imagePath] is the locally picked photo (guest records have no server
  /// image). WEBP is skipped because the Dart PDF writer only embeds
  /// JPEG/PNG natively; the report is still generated without the photo.
  static Future<String> generate(PredictionRecord record,
      {String? imagePath}) async {
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
        italic: pw.Font.helveticaOblique(),
        boldItalic: pw.Font.helveticaBoldOblique(),
      ),
    );

    pw.MemoryImage? image = await _tryLoadImage(imagePath);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 40),
        footer: (context) => _footer(context),
        build: (context) => [
          _header(record),
          pw.SizedBox(height: 14),
          _metaRow(record),
          pw.SizedBox(height: 14),
          if (image != null) ...[
            _imageCard(image),
            pw.SizedBox(height: 14),
          ],
          _predictionBlock(record),
          pw.SizedBox(height: 14),
          _probabilitiesTable(record),
          pw.SizedBox(height: 14),
          _qualityBlock(record),
          pw.SizedBox(height: 14),
          _reliabilityBlock(record),
          if (record.wrongInputReport.warning.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _warningBlock(record.wrongInputReport.warning),
          ],
          pw.SizedBox(height: 14),
          _limitationsBlock(),
          pw.SizedBox(height: 10),
        ],
      ),
    );

    final dir = await getApplicationTemporaryDirectory();
    final safeRef = record.referenceId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    final file = File('${dir.path}/dermacheckerbd_guest_$safeRef.pdf');
    await file.writeAsBytes(await doc.save(), flush: true);
    return file.path;
  }

  // ------------------------------------------------------------- fragments

  static pw.Widget _header(PredictionRecord r) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#0F766E'),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'DermaCheckerBD',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 17,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Temporary skin-lesion analysis report (Guest Mode)',
                style: const pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 9.5,
                ),
              ),
            ],
          ),
          pw.Container(
            padding:
                const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#FFF7ED'),
              borderRadius:
                  const pw.BorderRadius.all(pw.Radius.circular(999)),
            ),
            child: pw.Text(
              'GUEST · NOT SAVED',
              style: pw.TextStyle(
                color: PdfColor.fromHex('#9A3412'),
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _metaRow(PredictionRecord r) {
    final created = r.createdAt.isNotEmpty
        ? Fmt.dateTime(r.createdAt)
        : DateTime.now().toString().split('.').first;
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        _metaCell('Reference', r.referenceId),
        _metaCell('Generated', created),
        _metaCell('Image', r.imageName.isEmpty ? '(unnamed)' : r.imageName),
      ],
    );
  }

  static pw.Widget _metaCell(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        margin: const pw.EdgeInsets.symmetric(horizontal: 3),
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: PdfColor.fromHex('#F1F5F4'),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label.toUpperCase(),
              style: pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#64748B'),
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              value,
              style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _imageCard(pw.MemoryImage image) {
    return pw.Center(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(6),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1')),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
        ),
        child: pw.ClipRRect(
          horizontalRadius: 6,
          verticalRadius: 6,
          child: pw.Image(
            image,
            width: 220,
            height: 220,
            fit: pw.BoxFit.cover,
          ),
        ),
      ),
    );
  }

  static pw.Widget _predictionBlock(PredictionRecord r) {
    final category = r.category.isEmpty
        ? kHamClassCategory[r.predictedClass] ?? ''
        : r.category;
    final categoryColor = switch (category) {
      'malignant' => PdfColor.fromHex('#DC2626'),
      'pre malignant' => PdfColor.fromHex('#F59E0B'),
      _ => PdfColor.fromHex('#16A34A'),
    };
    final pct = (r.confidence > 0 && r.confidence <= 1)
        ? r.confidence * 100
        : r.confidencePercent;

    return _sectionCard(
      title: 'Prediction',
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                r.predictedClass.toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 26,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#173447'),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Container(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: pw.BoxDecoration(
                  color: categoryColor,
                  borderRadius:
                      const pw.BorderRadius.all(pw.Radius.circular(999)),
                ),
                child: pw.Text(
                  category.toUpperCase(),
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            r.predictedName,
            style: pw.TextStyle(
              fontSize: 12.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#173447'),
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            'Confidence: ${pct.toStringAsFixed(1)}%',
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          _bar(pct / 100, categoryColor),
          pw.SizedBox(height: 6),
          pw.Text(
            'Experimental research output — not a medical diagnosis.',
            style: pw.TextStyle(
              fontSize: 8,
              fontStyle: pw.FontStyle.italic,
              color: PdfColor.fromHex('#64748B'),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _probabilitiesTable(PredictionRecord r) {
    final rows = kOrderedProbabilities(r);
    return _sectionCard(
      title: 'Class probabilities',
      child: pw.Table(
        border: pw.TableBorder.all(
          color: PdfColor.fromHex('#E2E8F0'),
          width: 0.5,
        ),
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F4')),
            children: [
              _cell('Class', header: true),
              _cell('Condition', header: true),
              _cell('Probability', header: true),
            ],
          ),
          for (final row in rows)
            pw.TableRow(
              children: [
                _cell(row.code.toUpperCase(),
                    bold: row.code == r.predictedClass),
                _cell(kHamClassNames[row.code] ?? row.code,
                    bold: row.code == r.predictedClass),
                _cell('${(row.p * 100).toStringAsFixed(1)}%',
                    bold: row.code == r.predictedClass),
              ],
            ),
        ],
      ),
    );
  }

  static pw.Widget _qualityBlock(PredictionRecord r) {
    final q = r.qualityReport;
    if (q.isEmpty) {
      return pw.SizedBox.shrink();
    }
    return _sectionCard(
      title: 'Image quality — ${q.overallScore.round()}/100 '
          '(${q.suitable ? 'suitable' : 'needs attention'})',
      child: pw.Column(
        children: [
          for (final c in q.checks)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    c.passed ? '[PASS]' : '[WARN]',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: c.passed
                          ? PdfColor.fromHex('#16A34A')
                          : PdfColor.fromHex('#D97706'),
                    ),
                  ),
                  pw.SizedBox(width: 6),
                  pw.Expanded(
                    child: pw.Text(
                      '${c.label}'
                      '${c.value != null && c.value.toString().isNotEmpty ? ' — ${c.value}' : ''}'
                      '${c.message.isNotEmpty ? '. ${c.message}' : ''}',
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        color: PdfColor.fromHex('#334155'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _reliabilityBlock(PredictionRecord r) {
    final rel = r.reliabilityReport;
    if (rel.isEmpty) return pw.SizedBox.shrink();
    return _sectionCard(
      title: 'Prediction stability (reliability check)',
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Bullet(
            text:
                'Agreement across mild transforms: ${rel.agreementPct.toStringAsFixed(0)}% '
                '(threshold ${rel.stabilityThreshold.toStringAsFixed(0)}%) — '
                '${rel.stable ? 'STABLE' : 'UNSTABLE'}',
            style: pw.TextStyle(fontSize: 9),
          ),
          if (rel.flippedClasses.isNotEmpty)
            pw.Bullet(
              text: 'Classes seen after transforms: '
                  '${rel.flippedClasses.map((f) => f.className).toSet().join(', ')}',
              style: pw.TextStyle(fontSize: 9),
            ),
          pw.Bullet(
            text: 'Confidence spread: ${rel.confidenceSpread.toStringAsFixed(1)}',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Stability describes model behaviour, not medical correctness.',
            style: pw.TextStyle(
              fontSize: 8,
              fontStyle: pw.FontStyle.italic,
              color: PdfColor.fromHex('#64748B'),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _warningBlock(String warning) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#FFF8ED'),
        border: pw.Border.all(color: PdfColor.fromHex('#F0D9BD')),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Text(
        warning,
        style: pw.TextStyle(
          fontSize: 9,
          color: PdfColor.fromHex('#82572F'),
        ),
      ),
    );
  }

  static pw.Widget _limitationsBlock() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#FFF3F1'),
        border: pw.Border.all(color: PdfColor.fromHex('#F0C8C3')),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Important limitations',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#7F302D'),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'This experimental research prototype is not a medical diagnostic tool. '
            'The model can be wrong even when confidence and stability are high. '
            'Consult a qualified dermatologist for assessment. If a lesion is '
            'changing, bleeding, growing, or painful, do not delay professional '
            'care based on this result.',
            style: pw.TextStyle(
              fontSize: 8.5,
              color: PdfColor.fromHex('#76413E'),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- helpers

  static pw.Widget _sectionCard({required String title, required pw.Widget child}) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0')),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#173447'),
            ),
          ),
          pw.SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  static pw.Widget _bar(double fraction, PdfColor color) {
    const double totalWidth = 460;
    final clamped = fraction.clamp(0.0, 1.0);
    return pw.Container(
      width: totalWidth,
      height: 6,
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#E2E8F0'),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
      ),
      alignment: pw.Alignment.centerLeft,
      child: pw.Container(
        width: totalWidth * clamped,
        height: 6,
        decoration: pw.BoxDecoration(
          color: color,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
        ),
      ),
    );
  }

  static pw.Widget _cell(String text,
      {bool header = false, bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: header ? 8 : 8.8,
          fontWeight: (header || bold) ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: header
              ? PdfColor.fromHex('#475569')
              : PdfColor.fromHex('#173447'),
        ),
      ),
    );
  }

  static pw.Widget _footer(pw.Context context) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _divider(),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Generated locally in Guest Mode — a temporary file, not saved '
                'to any account or server.',
                style: pw.TextStyle(
                  fontSize: 7.5,
                  color: PdfColor.fromHex('#64748B'),
                ),
              ),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: pw.TextStyle(
                  fontSize: 7.5,
                  color: PdfColor.fromHex('#64748B'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _divider() =>
      pw.Container(height: 0.6, color: PdfColor.fromHex('#CBD5E1'));

  static Future<pw.MemoryImage?> _tryLoadImage(String? path) async {
    if (path == null || path.isEmpty) return null;
    final lower = path.toLowerCase();
    final supported = lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png');
    if (!supported) return null;
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final size = (await file.stat()).size;
      if (size > 8 * 1024 * 1024) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }
}

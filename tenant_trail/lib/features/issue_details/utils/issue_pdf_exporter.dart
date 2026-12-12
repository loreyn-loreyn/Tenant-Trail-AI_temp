import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../backend/models/issue_detail_data.dart';
import '../models/trail_step.dart';
import 'detail_format.dart';

Future<void> exportIssuePdf(
  IssueDetailData data, {
  required String title,
  required String category,
}) async {
  final bytes = await _buildPdfBytes(data, title: title, category: category);
  final safeTicket = data.issue.ticketNo.replaceAll(
    RegExp(r'[^A-Za-z0-9_-]'),
    '',
  );
  final filename = safeTicket.isNotEmpty
      ? 'TenantTrail_$safeTicket.pdf'
      : 'TenantTrail_Maintenance_Record.pdf';
  await Printing.sharePdf(bytes: bytes, filename: filename);
}

String _pdfSafe(String text) => text
    .replaceAll('\u2022', '|')
    .replaceAll('\u00B7', '|')
    .replaceAll('\u2013', '-')
    .replaceAll('\u2014', '-')
    .replaceAll('\u2018', "'")
    .replaceAll('\u2019', "'")
    .replaceAll('\u201C', '"')
    .replaceAll('\u201D', '"')
    .replaceAll(RegExp(r'[^\x20-\x7E\n]'), '');

Future<Uint8List> _buildPdfBytes(
  IssueDetailData data, {
  required String title,
  required String category,
}) async {
  final doc = pw.Document();
  final issue = data.issue;
  final steps = buildTrail(data);

  const forest = PdfColor.fromInt(0xFF163B26);
  const forestSoft = PdfColor.fromInt(0xFFEAF3EC);
  const ink = PdfColor.fromInt(0xFF18221C);
  const muted = PdfColor.fromInt(0xFF4E5D53);
  const line = PdfColor.fromInt(0xFFE2DFD5);
  const paper = PdfColor.fromInt(0xFFF6F5F0);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      footer: (ctx) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 10),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: line, width: 0.8)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Tenant Trail - Maintenance Resolution Record',
              style: const pw.TextStyle(fontSize: 9, color: muted),
            ),
            pw.Text(
              'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: muted),
            ),
          ],
        ),
      ),
      build: (ctx) => [
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(20),
          decoration: pw.BoxDecoration(
            color: forest,
            borderRadius: pw.BorderRadius.circular(10),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'TENANT TRAIL',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 1.4,
                      color: PdfColors.white,
                    ),
                  ),
                  if (issue.ticketNo.isNotEmpty)
                    pw.Text(
                      'Issue #${issue.ticketNo}',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                _pdfSafe(title),
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                _pdfSafe(
                  issue.unitNumber != null && issue.unitNumber!.isNotEmpty
                      ? '$category  |  ${issue.unitNumber}'
                      : category,
                ),
                style: const pw.TextStyle(
                  fontSize: 11,
                  color: PdfColors.grey200,
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 16),

        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: pw.BoxDecoration(
            color: paper,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(color: line),
          ),
          child: pw.Row(
            children: [
              _summaryItem('Status', issue.status.label, ink, muted),
              _summaryItem('Priority', issue.urgency.label, ink, muted),
              _summaryItem(
                'Logged',
                '${fmtDate(issue.createdAt)}, ${fmtTime(issue.createdAt)}',
                ink,
                muted,
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 18),

        _sectionHeading('Description', forest),
        pw.SizedBox(height: 6),
        pw.Text(
          _pdfSafe(issue.description),
          style: const pw.TextStyle(fontSize: 11.5, lineSpacing: 4, color: ink),
        ),

        if (data.schedule != null) ...[
          pw.SizedBox(height: 18),
          _sectionHeading('Repair Schedule', forest),
          pw.SizedBox(height: 6),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: forestSoft,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Text(
              _pdfSafe(
                '${fmtDate(data.schedule!.startsAt)}  |  '
                '${fmtTime(data.schedule!.startsAt)} - '
                '${fmtTime(data.schedule!.endsAt)}',
              ),
              style: pw.TextStyle(
                fontSize: 11.5,
                fontWeight: pw.FontWeight.bold,
                color: ink,
              ),
            ),
          ),
        ],

        if (steps.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          _sectionHeading('Resolution History', forest),
          pw.SizedBox(height: 8),
          for (final step in steps)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    width: 7,
                    height: 7,
                    margin: const pw.EdgeInsets.only(top: 4, right: 10),
                    decoration: const pw.BoxDecoration(
                      color: forest,
                      shape: pw.BoxShape.circle,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          _pdfSafe(step.title),
                          style: pw.TextStyle(
                            fontSize: 11.5,
                            fontWeight: pw.FontWeight.bold,
                            color: ink,
                          ),
                        ),
                        if (step.subtitle.isNotEmpty)
                          pw.Text(
                            _pdfSafe(step.subtitle),
                            style: const pw.TextStyle(
                              fontSize: 10,
                              color: muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],

        if (data.notes.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          _sectionHeading('Conversation Notes', forest),
          pw.SizedBox(height: 8),
          for (final note in data.notes)
            pw.Container(
              width: double.infinity,
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: paper,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: line),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        _pdfSafe(
                          '${note.authorName ?? 'Unknown'} '
                          '(${note.byLandlord ? 'Landlord' : 'Tenant'})',
                        ),
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                          color: ink,
                        ),
                      ),
                      pw.Text(
                        '${fmtDate(note.createdAt)}, ${fmtTime(note.createdAt)}',
                        style: const pw.TextStyle(fontSize: 9.5, color: muted),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    _pdfSafe(note.body),
                    style: const pw.TextStyle(
                      fontSize: 11,
                      lineSpacing: 3,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    ),
  );

  return doc.save();
}

pw.Widget _summaryItem(
  String label,
  String value,
  PdfColor ink,
  PdfColor muted,
) {
  return pw.Expanded(
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: pw.TextStyle(fontSize: 9.5, color: muted)),
        pw.SizedBox(height: 3),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 11.5,
            fontWeight: pw.FontWeight.bold,
            color: ink,
          ),
        ),
      ],
    ),
  );
}

pw.Widget _sectionHeading(String text, PdfColor color) {
  return pw.Text(
    text.toUpperCase(),
    style: pw.TextStyle(
      fontSize: 10,
      fontWeight: pw.FontWeight.bold,
      letterSpacing: 0.8,
      color: color,
    ),
  );
}

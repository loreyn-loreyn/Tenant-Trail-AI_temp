import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tenant_trail/backend/models/enums.dart';
import 'package:tenant_trail/backend/models/issue.dart';
import 'package:tenant_trail/backend/models/issue_detail_data.dart';
import 'package:tenant_trail/backend/models/issue_event.dart';
import 'package:tenant_trail/backend/models/issue_note.dart';
import 'package:tenant_trail/features/home/landlord/resolution_estimates.dart';
import 'package:tenant_trail/features/issue_details/utils/repair_summary.dart';
import 'package:tenant_trail/features/log_issue/data/category_suggester.dart';
import 'package:tenant_trail/features/log_issue/data/evidence_quality.dart';
import 'package:tenant_trail/features/log_issue/data/repair_text_signals.dart';
import 'package:tenant_trail/features/log_issue/data/repair_urgency.dart';
import 'package:tenant_trail/features/log_issue/data/similar_reports.dart';
import 'package:tenant_trail/features/log_issue/models/repair_issue.dart';

final _reportedAt = DateTime.utc(2026, 10, 1);

Issue _issue(
  String id,
  String text, {
  String unit = 'unit-a',
  IssueStatus status = IssueStatus.reported,
  bool isDraft = false,
}) => Issue(
  id: id,
  title: text,
  description: text,
  category: 'Plumbing',
  urgency: Urgency.mid,
  unitId: unit,
  reportedBy: 'tenant',
  status: status,
  isDraft: isDraft,
  createdAt: _reportedAt,
  updatedAt: _reportedAt.add(const Duration(days: 30)),
);

IssueDetailData _completed(int hours) {
  final issue = _issue(
    'issue-$hours',
    'Clogged sink',
    status: IssueStatus.resolved,
  );
  return IssueDetailData(
    issue: issue,
    events: [
      IssueEvent(
        id: 'reported-$hours',
        issueId: issue.id,
        type: IssueEventType.reported,
        createdAt: _reportedAt,
      ),
      IssueEvent(
        id: 'resolved-$hours',
        issueId: issue.id,
        type: IssueEventType.resolved,
        createdAt: _reportedAt.add(Duration(hours: hours)),
      ),
    ],
  );
}

void main() {
  test('supports short, colloquial, and Taglish descriptions', () {
    final model = CategorySuggester.fromJson(
      File('assets/ai/repair_category_model.json').readAsStringSync(),
    );
    const examples = {
      'broken doorknob': 'Structural Damage',
      'The front door handle came off': 'Structural Damage',
      'The bedroom floor flexes under my weight.': 'Structural Damage',
      'water keeps pooling the sink': 'Plumbing',
      'water pooling under the sink': 'Water Leakage',
      'water keeps pooling under the kitchen sink': 'Water Leakage',
      'Water keeps pooling on the floor by the sink': 'Water Leakage',
      'Barado yung lababo': 'Plumbing',
      'May tumutulong tubig sa kisame kapag umuulan': 'Water Leakage',
      'May daga sa ilalim ng kitchen sink': 'Pest Control',
      'Hindi na lumalamig yung aircon': 'Appliances',
      'Walàng kuryente sa bedroom': 'Electrical',
      'Overflowing trash in the lobby': 'Cleaning and Sanitation',
    };
    for (final example in examples.entries) {
      expect(model.suggest(example.key), example.value, reason: example.key);
    }
    expect(model.suggest('Need help ASAP.'), isNull);
    expect(
      model.suggest('The door knob broke and the outlet is sparking.'),
      isNull,
    );
    expect(
      repairCategoryClues('The door knob broke and the outlet is sparking.'),
      {'Structural Damage', 'Electrical'},
    );
  });

  test('urgency flags explicit cues and ignores common negations', () {
    expect(
      repairUrgencySuggestion('The wall outlet sparks.')?.level,
      IssueUrgencyChoice.high,
    );
    expect(
      repairUrgencySuggestion('The toilet will not flush.')?.level,
      IssueUrgencyChoice.mid,
    );
    expect(
      repairUrgencySuggestion('No water from the shower.')?.level,
      IssueUrgencyChoice.mid,
    );
    expect(
      repairUrgencySuggestion('A paint scuff on the wall.')?.level,
      IssueUrgencyChoice.low,
    );
    expect(repairUrgencySuggestion('No sparks. The light flickers.'), isNull);
    expect(
      repairUrgencySuggestion('The smoke alarm needs a new battery.'),
      isNull,
    );
  });

  test('similar reports exclude other units, drafts, and closed tickets', () {
    final related = _issue(
      'related',
      'The kitchen sink pipe burst and is leaking water.',
    );
    final reports = [
      _issue('unrelated', 'The kitchen sink drain is clogged.'),
      related,
      related.copyWith(id: 'other-unit', unitId: 'unit-b'),
      related.copyWith(id: 'draft', isDraft: true),
      related.copyWith(id: 'closed', status: IssueStatus.resolved),
    ];
    final matches = rankSimilarReports(
      description: 'Water keeps pooling under the kitchen sink.',
      unitId: 'unit-a',
      reports: reports,
    );
    expect(matches.map((issue) => issue.id), ['related']);
    expect(
      rankSimilarReports(
        description: 'Water keeps pooling the sink.',
        unitId: 'unit-a',
        reports: reports,
      ).map((issue) => issue.id),
      ['unrelated'],
    );
  });

  test('repair summaries quote a recent action and preserve its source', () {
    final issue = _issue('report', 'Clogged sink');
    IssueNote note(String body) => IssueNote(
      id: body,
      issueId: issue.id,
      authorId: 'landlord',
      body: body,
      createdAt: _reportedAt,
    );
    final detail = IssueDetailData(
      issue: issue,
      notes: [note('Plumber booked for Thursday.'), note('Thanks!')],
    );
    expect(
      selectRepairSummaryNote(detail)?.body,
      'Plumber booked for Thursday.',
    );
  });

  test('repair estimates use status events, ignoring missing timestamps', () {
    final estimates = estimateResolutionTimes([
      _completed(4),
      _completed(24),
      _completed(120),
      _completed(80).copyWith(events: []),
    ]);
    expect(estimates['Plumbing'], (median: const Duration(days: 1), count: 3));
  });

  testWidgets(
    'photo check distinguishes dark, low-detail, and detailed images',
    (tester) async {
      Future<XFile> sample(ui.Color background, {bool detailed = false}) async {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder)
          ..drawColor(background, ui.BlendMode.src);
        if (detailed) {
          final ink = ui.Paint()..color = const ui.Color(0xFF000000);
          for (var x = 0; x < 80; x += 8) {
            canvas.drawRect(ui.Rect.fromLTWH(x.toDouble(), 0, 4, 80), ink);
          }
        }
        final picture = recorder.endRecording();
        final image = await picture.toImage(80, 80);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        picture.dispose();
        return XFile.fromData(
          bytes!.buffer.asUint8List(),
          mimeType: 'image/png',
        );
      }

      await tester.runAsync(() async {
        expect(
          await checkEvidenceQuality(await sample(const ui.Color(0xFF080808))),
          EvidenceQuality.dark,
        );
        expect(
          await checkEvidenceQuality(await sample(const ui.Color(0xFFAAAAAA))),
          EvidenceQuality.lowDetail,
        );
        expect(
          await checkEvidenceQuality(
            await sample(const ui.Color(0xFFFFFFFF), detailed: true),
          ),
          isNull,
        );
      });
    },
  );
}

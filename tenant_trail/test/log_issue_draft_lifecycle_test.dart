import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tenant_trail/features/log_issue/log_issue.dart';

const _properties = [
  RentalProperty(
    id: 'sun',
    name: 'Sunrise Apartment',
    units: [
      RentalUnit(id: '401', name: 'Suite 401'),
      RentalUnit(id: '402', name: 'Suite 402'),
    ],
  ),
];

Future<void> _tapText(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target.first);
  await tester.pump();
  await tester.tap(target.first);
  await tester.pumpAndSettle();
}

Future<void> _fillValidLandlordForm(WidgetTester tester) async {
  await _tapText(tester, 'Select property or unit');
  await _tapText(tester, 'Suite 402');
  await _tapText(tester, 'Select a category');
  await _tapText(tester, 'Plumbing');
  await _tapText(tester, 'High');
  await tester.enterText(
    find.byType(TextFormField),
    'Water is leaking under the sink.',
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'saving a draft creates and retains draft ID without publishing',
    (tester) async {
      final calls = <({String? issueId, String description})>[];
      var published = false;
      var uploaded = false;
      String? latestDraftId;

      await tester.pumpWidget(
        MaterialApp(
          home: LandlordLogIssueScreen(
            loadProperties: () async => _properties,
            createOrUpdateDraft: (draft, {issueId}) async {
              calls.add((issueId: issueId, description: draft.description));
              return issueId ?? 'draft-101';
            },
            uploadDraftPhoto: (_, _) async => uploaded = true,
            publishDraft: (_) async => published = true,
            deleteDraft: (_) async {},
            onDraftIdChanged: (id) => latestDraftId = id,
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField), 'Leaky tap');
      await _tapText(tester, 'Save draft');

      expect(calls, [(issueId: null, description: 'Leaky tap')]);
      expect(latestDraftId, 'draft-101');
      expect(find.text('Draft saved.'), findsOneWidget);
      expect(find.text('Draft saved'), findsOneWidget);
      expect(find.text('Delete draft'), findsOneWidget);
      expect(uploaded, isFalse);
      expect(published, isFalse);

      await tester.enterText(
        find.byType(TextFormField),
        'Leaky tap in kitchen',
      );
      await _tapText(tester, 'Save draft');

      expect(calls, [
        (issueId: null, description: 'Leaky tap'),
        (issueId: 'draft-101', description: 'Leaky tap in kitchen'),
      ]);
      expect(published, isFalse);
    },
  );

  testWidgets('tenant draft retains rental location on save', (tester) async {
    RepairIssueDraft? savedDraft;
    String? savedId;

    await tester.pumpWidget(
      MaterialApp(
        home: TenantLogIssueScreen(
          rentalLocation: (propertyId: 'sun', unitId: '402'),
          createOrUpdateDraft: (draft, {issueId}) async {
            savedDraft = draft;
            savedId = issueId ?? 'tenant-draft-1';
            return savedId!;
          },
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), 'Broken latch');
    await _tapText(tester, 'Save draft');

    expect(savedId, 'tenant-draft-1');
    expect(savedDraft?.propertyId, 'sun');
    expect(savedDraft?.unitId, '402');
    expect(savedDraft?.description, 'Broken latch');
  });

  testWidgets('reopening a draft restores fields and supports deletion', (
    tester,
  ) async {
    final deletedIds = <String>[];
    var onDeletedCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: LandlordLogIssueScreen(
          loadProperties: () async => _properties,
          initialDraftId: 'draft-77',
          initialDraft: (
            propertyId: 'sun',
            unitId: '402',
            category: 'Plumbing',
            urgency: IssueUrgencyChoice.mid,
            description: 'Existing draft issue description',
            photos: const [],
          ),
          deleteDraft: (id) async => deletedIds.add(id),
          onDraftDeleted: () => onDeletedCalled = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Suite 402'), findsOneWidget);
    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Existing draft issue description'), findsOneWidget);
    expect(find.text('Delete draft'), findsOneWidget);

    await _tapText(tester, 'Delete draft');

    expect(deletedIds, ['draft-77']);
    expect(onDeletedCalled, isTrue);
    expect(find.text('Draft deleted.'), findsOneWidget);
    expect(find.text('Existing draft issue description'), findsNothing);
    expect(find.text('Select property or unit'), findsOneWidget);
    expect(find.text('Delete draft'), findsNothing);
  });

  testWidgets(
    'posting follows create draft -> upload photos -> publish sequence',
    (tester) async {
      final events = <String>[];
      final photos = [XFile('photo_1.jpg'), XFile('photo_2.jpg')];

      await tester.pumpWidget(
        MaterialApp(
          home: TenantLogIssueScreen(
            rentalLocation: (propertyId: 'sun', unitId: '402'),
            initialDraft: (
              propertyId: 'sun',
              unitId: '402',
              category: 'Electrical',
              urgency: IssueUrgencyChoice.high,
              description: 'Sparking outlet near kitchen counter.',
              photos: photos,
            ),
            createOrUpdateDraft: (draft, {issueId}) async {
              events.add('draft:${issueId ?? 'new'}');
              return 'issue-42';
            },
            uploadDraftPhoto: (issueId, photo) async {
              events.add('upload:$issueId:${photo.path}');
            },
            publishDraft: (issueId) async {
              events.add('publish:$issueId');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Post to Timeline');

      expect(events, [
        'draft:new',
        'upload:issue-42:photo_1.jpg',
        'upload:issue-42:photo_2.jpg',
        'publish:issue-42',
      ]);
      expect(find.text('Report posted to Timeline.'), findsOneWidget);
      expect(find.text('Optional | 0 of 3 added'), findsOneWidget);
    },
  );

  testWidgets(
    'failed photo upload preserves draft and retries only unuploaded photos',
    (tester) async {
      final events = <String>[];
      var failSecondPhoto = true;
      final photos = [
        XFile('photo_1.jpg'),
        XFile('photo_2.jpg'),
        XFile('photo_3.jpg'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: LandlordLogIssueScreen(
            loadProperties: () async => _properties,
            initialDraft: (
              propertyId: 'sun',
              unitId: '402',
              category: 'Plumbing',
              urgency: IssueUrgencyChoice.high,
              description: 'Leaking pipe inside bathroom wall.',
              photos: photos,
            ),
            createOrUpdateDraft: (draft, {issueId}) async {
              events.add('draft:${issueId ?? 'new'}');
              return issueId ?? 'issue-99';
            },
            uploadDraftPhoto: (issueId, photo) async {
              events.add('upload:$issueId:${photo.path}');
              if (failSecondPhoto && photo.path == 'photo_2.jpg') {
                throw StateError('network error');
              }
            },
            publishDraft: (issueId) async {
              events.add('publish:$issueId');
            },
            deleteDraft: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Optional | 3 of 3 added'), findsOneWidget);

      await _tapText(tester, 'Post to Timeline');

      expect(events, [
        'draft:new',
        'upload:issue-99:photo_1.jpg',
        'upload:issue-99:photo_2.jpg',
      ]);
      expect(find.text('Draft saved'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Uploaded evidence photo 1'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Upload failed for evidence photo 2'),
        findsOneWidget,
      );
      expect(find.text('Leaking pipe inside bathroom wall.'), findsOneWidget);

      failSecondPhoto = false;
      events.clear();
      await _tapText(tester, 'Retry');

      expect(events, [
        'draft:issue-99',
        'upload:issue-99:photo_2.jpg',
        'upload:issue-99:photo_3.jpg',
        'publish:issue-99',
      ]);
      expect(find.text('Report posted to Timeline.'), findsOneWidget);
    },
  );

  testWidgets(
    'removing a failed photo allows publishing remaining uploaded photos',
    (tester) async {
      final events = <String>[];
      final photos = [XFile('photo_1.jpg'), XFile('photo_2.jpg')];

      await tester.pumpWidget(
        MaterialApp(
          home: TenantLogIssueScreen(
            rentalLocation: (propertyId: 'sun', unitId: '402'),
            initialDraft: (
              propertyId: 'sun',
              unitId: '402',
              category: 'Plumbing',
              urgency: IssueUrgencyChoice.mid,
              description: 'Slow drain in shower stall.',
              photos: photos,
            ),
            createOrUpdateDraft: (draft, {issueId}) async {
              events.add('draft:${issueId ?? 'new'}');
              return issueId ?? 'issue-55';
            },
            uploadDraftPhoto: (issueId, photo) async {
              events.add('upload:$issueId:${photo.path}');
              if (photo.path == 'photo_2.jpg') {
                throw StateError('corrupted file');
              }
            },
            publishDraft: (issueId) async {
              events.add('publish:$issueId');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Post to Timeline');
      expect(events, [
        'draft:new',
        'upload:issue-55:photo_1.jpg',
        'upload:issue-55:photo_2.jpg',
      ]);

      final removeSecond = find.byTooltip('Remove evidence photo 2');
      await tester.ensureVisible(removeSecond);
      await tester.tap(removeSecond);
      await tester.pumpAndSettle();

      expect(find.text('Optional | 1 of 3 added'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);

      events.clear();
      await _tapText(tester, 'Post to Timeline');
      expect(events, ['draft:issue-55', 'publish:issue-55']);
      expect(find.text('Report posted to Timeline.'), findsOneWidget);
    },
  );

  testWidgets(
    'prevents duplicate submissions while draft posting is in flight',
    (tester) async {
      final pendingUpload = Completer<void>();
      var draftCalls = 0;
      var publishCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: LandlordLogIssueScreen(
            loadProperties: () async => _properties,
            initialDraft: (
              propertyId: 'sun',
              unitId: '402',
              category: 'Plumbing',
              urgency: IssueUrgencyChoice.high,
              description: 'Duplicate tap guard check.',
              photos: [XFile('photo_1.jpg')],
            ),
            createOrUpdateDraft: (draft, {issueId}) async {
              draftCalls++;
              return issueId ?? 'issue-busy';
            },
            uploadDraftPhoto: (_, _) => pendingUpload.future,
            publishDraft: (_) async => publishCalls++,
            deleteDraft: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final postButton = find.widgetWithText(FilledButton, 'Post to Timeline');
      await tester.ensureVisible(postButton);
      await tester.tap(postButton);
      await tester.pump();

      final loadingButton = find.widgetWithText(FilledButton, 'Posting…');
      expect(tester.widget<FilledButton>(loadingButton).onPressed, isNull);
      final saveButton = find.widgetWithText(TextButton, 'Save draft');
      expect(tester.widget<TextButton>(saveButton).onPressed, isNull);
      expect(draftCalls, 1);
      expect(publishCalls, 0);

      pendingUpload.complete();
      await tester.pumpAndSettle();

      expect(publishCalls, 1);
      expect(find.text('Report posted to Timeline.'), findsOneWidget);
    },
  );

  testWidgets(
    'reopened draft with existing location validates and posts cleanly',
    (tester) async {
      final events = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: LandlordLogIssueScreen(
            loadProperties: () async => _properties,
            createOrUpdateDraft: (draft, {issueId}) async {
              events.add('draft:${issueId ?? 'new'}');
              return issueId ?? 'issue-1';
            },
            publishDraft: (issueId) async => events.add('publish:$issueId'),
          ),
        ),
      );

      await _fillValidLandlordForm(tester);
      await _tapText(tester, 'Post to Timeline');

      expect(events, ['draft:new', 'publish:issue-1']);
      expect(find.text('Report posted to Timeline.'), findsOneWidget);
    },
  );

  testWidgets(
    'publish failure preserves draft and uploaded photos without re-uploading on retry',
    (tester) async {
      final events = <String>[];
      var failPublish = true;

      await tester.pumpWidget(
        MaterialApp(
          home: TenantLogIssueScreen(
            rentalLocation: (propertyId: 'sun', unitId: '402'),
            initialDraft: (
              propertyId: 'sun',
              unitId: '402',
              category: 'Plumbing',
              urgency: IssueUrgencyChoice.high,
              description: 'Publish failure retry check.',
              photos: [XFile('photo_1.jpg')],
            ),
            createOrUpdateDraft: (draft, {issueId}) async {
              events.add('draft:${issueId ?? 'new'}');
              return issueId ?? 'issue-88';
            },
            uploadDraftPhoto: (issueId, photo) async {
              events.add('upload:$issueId:${photo.path}');
            },
            publishDraft: (issueId) async {
              events.add('publish:$issueId');
              if (failPublish) throw StateError('server timeout');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Post to Timeline');
      expect(events, [
        'draft:new',
        'upload:issue-88:photo_1.jpg',
        'publish:issue-88',
      ]);
      expect(find.text('Draft saved'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Uploaded evidence photo 1'),
        findsOneWidget,
      );

      failPublish = false;
      events.clear();
      await _tapText(tester, 'Retry');

      expect(events, ['draft:issue-88', 'publish:issue-88']);
      expect(find.text('Report posted to Timeline.'), findsOneWidget);
    },
  );
}

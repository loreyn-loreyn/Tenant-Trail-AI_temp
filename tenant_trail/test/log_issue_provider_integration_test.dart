import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tenant_trail/backend/data/mock/mock_issue_repository.dart';
import 'package:tenant_trail/backend/data/mock/mock_store.dart';
import 'package:tenant_trail/backend/models/enums.dart';
import 'package:tenant_trail/backend/models/issue.dart';
import 'package:tenant_trail/backend/models/issue_photo.dart';
import 'package:tenant_trail/backend/providers.dart';
import 'package:tenant_trail/backend/repositories/issue_repository.dart';
import 'package:tenant_trail/features/log_issue/data/evidence_photo_compressor.dart';
import 'package:tenant_trail/features/log_issue/data/log_issue_repository_adapter.dart';
import 'package:tenant_trail/features/log_issue/log_issue.dart';
import 'package:tenant_trail/backend/models/user_profile.dart';

class _ConfigurableMockIssueRepository extends MockIssueRepository {
  _ConfigurableMockIssueRepository(super.store);

  bool failSecondUpload = false;
  bool failDeletePhoto = false;
  bool failSaveDraft = false;
  bool failPublishDraft = false;
  int uploadCallCount = 0;

  @override
  Future<Issue> saveDraft(IssueDraftInput input) async {
    if (failSaveDraft) {
      throw const IssueRepositoryException('Unable to save draft right now.');
    }
    return super.saveDraft(input);
  }

  @override
  Future<Issue> publishDraft(String issueId) async {
    if (failPublishDraft) {
      throw const IssueRepositoryException(
        'Unable to publish draft right now.',
      );
    }
    return super.publishDraft(issueId);
  }

  @override
  Future<IssuePhoto> uploadPhoto({
    required String issueId,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    uploadCallCount++;
    if (failSecondUpload && uploadCallCount == 2) {
      throw const IssueRepositoryException('Upload interrupted.');
    }
    return super.uploadPhoto(
      issueId: issueId,
      bytes: bytes,
      contentType: contentType,
    );
  }

  @override
  Future<void> deletePhoto({
    required String issueId,
    required String photoId,
  }) async {
    if (failDeletePhoto) {
      throw const IssueRepositoryException(
        'Could not remove photo from server.',
      );
    }
    return super.deletePhoto(issueId: issueId, photoId: photoId);
  }
}

List<RentalProperty> _propertiesFromContainer(ProviderContainer container) {
  final units = loadMockLandlordUnits(container);
  final grouped = <String, ({String name, List<RentalUnit> units})>{};
  for (final item in units) {
    grouped
        .putIfAbsent(
          item.propertyId,
          () => (name: item.propertyName, units: []),
        )
        .units
        .add(RentalUnit(id: item.unitId, name: item.unitName));
  }
  return [
    for (final entry in grouped.entries)
      RentalProperty(
        id: entry.key,
        name: entry.value.name,
        units: entry.value.units,
      ),
  ];
}

Future<void> _tapText(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target.first);
  await tester.pump();
  await tester.tap(target.first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'landlord ProviderScope loads mock units, switches units cleanly, saves draft without timeline leak, and publishes',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.tenant);
      final repository = MockIssueRepository(store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                final container = ProviderScope.containerOf(
                  context,
                  listen: false,
                );
                ensureMockRoleSession(container, UserRole.landlord);
                return LandlordLogIssueScreen(
                  loadProperties: () async =>
                      _propertiesFromContainer(container),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(store.currentUser.role, UserRole.landlord);
      expect(store.currentUser.userId, 'user-landlord-1');

      await _tapText(tester, 'Select property or unit');
      expect(find.text('Sunset Heights'), findsOneWidget);
      expect(find.text('Unit 4B'), findsOneWidget);
      expect(find.text('Unit 1C'), findsOneWidget);
      expect(find.text('Green Valley Estates'), findsOneWidget);
      expect(find.text('Unit 12A'), findsOneWidget);

      await _tapText(tester, 'Unit 4B');
      await _tapText(tester, 'Select a category');
      await _tapText(tester, 'Electrical');
      await _tapText(tester, 'Mid');
      await tester.enterText(
        find.byType(TextFormField),
        'Lobby intercom panel loses power.',
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Save draft');
      expect(find.text('Draft saved.'), findsOneWidget);

      final firstDrafts = await repository.listDrafts();
      expect(firstDrafts, hasLength(1));
      final retainedId = firstDrafts.single.id;
      expect(firstDrafts.single.isDraft, isTrue);
      expect(firstDrafts.single.unitId, 'unit-4b');
      expect(
        (await repository.listTimelineIssues()).any((i) => i.id == retainedId),
        isFalse,
      );

      await _tapText(tester, 'Sunset Heights');
      await _tapText(tester, 'Unit 12A');
      await _tapText(tester, 'Save draft');
      expect(find.text('Draft saved.'), findsOneWidget);

      final updatedDrafts = await repository.listDrafts();
      expect(updatedDrafts, hasLength(1));
      expect(updatedDrafts.single.id, retainedId);
      expect(updatedDrafts.single.unitId, 'unit-12a');
      expect(updatedDrafts.single.isDraft, isTrue);

      await _tapText(tester, 'Post to Timeline');
      expect(find.text('Report posted to Timeline.'), findsOneWidget);
      expect(await repository.listDrafts(), isEmpty);

      final published = store.issues[retainedId]!;
      expect(published.isDraft, isFalse);
      expect(published.unitId, 'unit-12a');
      expect(published.reportedBy, 'user-landlord-1');
      expect(published.category, 'Electrical');
      expect(published.urgency, Urgency.mid);
      expect(published.description, 'Lobby intercom panel loses power.');
      expect(published.title, 'Electrical: Lobby intercom panel loses power.');
      expect(published.status, IssueStatus.reported);
      expect(published.ticketNo, startsWith('TT-'));
      expect(
        (await repository.listTimelineIssues()).any((i) => i.id == retainedId),
        isTrue,
      );
    },
  );

  testWidgets(
    'landlord ProviderScope flow saves, compresses, uploads to required path, and publishes to timeline',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.landlord);
      final repository = MockIssueRepository(store);
      final compressedBytes = Uint8List.fromList([10, 20, 30, 40]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                final container = ProviderScope.containerOf(
                  context,
                  listen: false,
                );
                return LandlordLogIssueScreen(
                  loadProperties: () async =>
                      _propertiesFromContainer(container),
                  initialDraft: (
                    propertyId: 'Sunset Heights',
                    unitId: 'unit-4b',
                    category: 'Plumbing',
                    urgency: IssueUrgencyChoice.high,
                    description: 'Main shutoff valve dripping.',
                    photos: [XFile('valve.jpg')],
                  ),
                  compressPhoto: (_) async => compressedBytes,
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Post to Timeline');

      expect(find.text('Report posted to Timeline.'), findsOneWidget);

      final timeline = await repository.listTimelineIssues();
      final created = timeline.firstWhere(
        (issue) => issue.description == 'Main shutoff valve dripping.',
      );
      expect(created.isDraft, isFalse);
      expect(created.unitId, 'unit-4b');
      expect(created.reportedBy, 'user-landlord-1');
      expect(created.category, 'Plumbing');
      expect(created.urgency, Urgency.high);
      expect(created.title, 'Plumbing: Main shutoff valve dripping.');
      expect(created.ticketNo, startsWith('TT-'));
      expect(created.photos, hasLength(1));
      expect(
        created.photos.single.storagePath,
        'issue-photos/${created.id}/${created.photos.single.id}.jpg',
      );
      expect(
        store.photoBytes[created.photos.single.storagePath],
        equals(compressedBytes),
      );
      expect(
        await repository.getSignedPhotoUrl(created.photos.single.storagePath),
        startsWith('mock://signed/${created.photos.single.storagePath}'),
      );

      store.currentUser = store.users['user-tenant-1']!;
      expect(
        (await repository.listTimelineIssues()).any((i) => i.id == created.id),
        isTrue,
      );
      store.currentUser = store.users['user-tenant-2']!;
      expect(
        (await repository.listTimelineIssues()).any((i) => i.id == created.id),
        isFalse,
      );
    },
  );

  testWidgets(
    'landlord reopens saved draft via Resume banner, restores unit and remote photo, and publishes',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.landlord);
      final repository = MockIssueRepository(store);

      final draft = await repository.saveDraft(
        const IssueDraftInput(
          unitId: 'unit-12a',
          title: 'Water Leakage: Balcony door seal',
          category: 'Water Leakage',
          urgency: Urgency.high,
          description: 'Rainwater seeps under balcony frame.',
        ),
      );
      await repository.uploadPhoto(
        issueId: draft.id,
        bytes: Uint8List.fromList([5, 6, 7]),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                final container = ProviderScope.containerOf(
                  context,
                  listen: false,
                );
                return LandlordLogIssueScreen(
                  loadProperties: () async =>
                      _propertiesFromContainer(container),
                  compressPhoto: (_) async => Uint8List.fromList([8, 9]),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('You have 1 saved draft.'), findsOneWidget);
      await _tapText(tester, 'Resume');

      expect(find.text('Green Valley Estates'), findsOneWidget);
      expect(find.text('Unit 12A'), findsOneWidget);
      expect(find.text('Water Leakage'), findsOneWidget);
      expect(find.text('Rainwater seeps under balcony frame.'), findsOneWidget);
      expect(find.text('Optional | 1 of 3 added'), findsOneWidget);

      await _tapText(tester, 'Post to Timeline');
      expect(find.text('Report posted to Timeline.'), findsOneWidget);

      final published = store.issues[draft.id]!;
      expect(published.isDraft, isFalse);
      expect(published.unitId, 'unit-12a');
      expect(store.photosForIssue(draft.id), hasLength(1));
    },
  );

  testWidgets(
    'tenant ProviderScope flow preserves draft on compression error and retries cleanly',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.tenant);
      final repository = MockIssueRepository(store);
      var failCompress = true;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: TenantLogIssueScreen(
              rentalLocation: (propertyId: 'Sunset Heights', unitId: 'unit-4b'),
              initialDraft: (
                propertyId: 'Sunset Heights',
                unitId: 'unit-4b',
                category: 'Electrical',
                urgency: IssueUrgencyChoice.high,
                description: 'Breaker trips whenever microwave runs.',
                photos: [XFile('breaker.jpg')],
              ),
              compressPhoto: (_) async {
                if (failCompress) {
                  throw const PhotoCompressionException(
                    'Corrupt image detected.',
                  );
                }
                return Uint8List.fromList([7, 8, 9]);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Post to Timeline');

      expect(
        find.text(
          'Corrupt image detected. Your draft is saved—retry or remove the photo to post.',
        ),
        findsWidgets,
      );
      expect(find.text('Draft saved'), findsOneWidget);
      final drafts = await repository.listDrafts();
      expect(drafts, hasLength(1));
      final savedDraftId = drafts.single.id;
      expect(store.photoBytes, isEmpty);

      failCompress = false;
      await _tapText(tester, 'Retry');

      expect(find.text('Report posted to Timeline.'), findsOneWidget);
      expect(await repository.listDrafts(), isEmpty);
      final published = store.issues[savedDraftId]!;
      expect(published.isDraft, isFalse);
      expect(store.photosForIssue(savedDraftId), hasLength(1));
    },
  );

  testWidgets(
    'empty compressed image data fails upload cleanly while preserving draft',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.tenant);
      final repository = MockIssueRepository(store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: TenantLogIssueScreen(
              initialDraft: (
                propertyId: '',
                unitId: 'unit-4b',
                category: 'Plumbing',
                urgency: IssueUrgencyChoice.mid,
                description: 'Empty compressed payload test.',
                photos: [XFile('empty.jpg')],
              ),
              compressPhoto: (_) async => Uint8List(0),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Post to Timeline');

      expect(
        find.text(
          'Some photos failed to upload. Your draft is saved—retry to post.',
        ),
        findsWidgets,
      );
      expect(find.text('Draft saved'), findsOneWidget);
      expect(await repository.listDrafts(), hasLength(1));
      expect(store.photoBytes, isEmpty);
    },
  );

  testWidgets(
    'failed photo upload retries only unuploaded photo and uploaded photo removal cleans up storage',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.tenant);
      final repository = _ConfigurableMockIssueRepository(store)
        ..failSecondUpload = true;
      String? trackedDraftId;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: TenantLogIssueScreen(
              rentalLocation: (propertyId: 'Sunset Heights', unitId: 'unit-4b'),
              initialDraft: (
                propertyId: 'Sunset Heights',
                unitId: 'unit-4b',
                category: 'Plumbing',
                urgency: IssueUrgencyChoice.mid,
                description: 'Slow drain in master bathroom shower.',
                photos: [XFile('p1.jpg'), XFile('p2.jpg')],
              ),
              compressPhoto: (file) async =>
                  Uint8List.fromList(file.path.codeUnits),
              onDraftIdChanged: (id) => trackedDraftId = id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Post to Timeline');

      expect(repository.uploadCallCount, 2);
      expect(trackedDraftId, isNotNull);
      expect(store.photosForIssue(trackedDraftId!), hasLength(1));
      expect(store.photoBytes, hasLength(1));

      repository.failDeletePhoto = true;
      final removeFirst = find.byTooltip('Remove evidence photo 1');
      await tester.ensureVisible(removeFirst);
      await tester.tap(removeFirst);
      await tester.pumpAndSettle();

      expect(find.text('Could not remove photo from server.'), findsOneWidget);
      expect(store.photosForIssue(trackedDraftId!), hasLength(1));

      repository.failDeletePhoto = false;
      await tester.ensureVisible(removeFirst);
      await tester.tap(removeFirst);
      await tester.pumpAndSettle();

      expect(store.photosForIssue(trackedDraftId!), isEmpty);
      expect(store.photoBytes, isEmpty);

      repository.failSecondUpload = false;
      await _tapText(tester, 'Post to Timeline');

      expect(find.text('Report posted to Timeline.'), findsOneWidget);
      final published = store.issues[trackedDraftId!]!;
      expect(published.isDraft, isFalse);
      final finalPhotos = store.photosForIssue(trackedDraftId!);
      expect(finalPhotos, hasLength(1));
      expect(
        store.photoBytes[finalPhotos.single.storagePath],
        equals(Uint8List.fromList('p2.jpg'.codeUnits)),
      );
    },
  );

  testWidgets(
    'repository saveDraft and publishDraft failures surface errors and allow retry',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.landlord);
      final repository = _ConfigurableMockIssueRepository(store)
        ..failSaveDraft = true;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                final container = ProviderScope.containerOf(
                  context,
                  listen: false,
                );
                return LandlordLogIssueScreen(
                  loadProperties: () async =>
                      _propertiesFromContainer(container),
                  initialDraft: (
                    propertyId: 'Sunset Heights',
                    unitId: 'unit-4b',
                    category: 'Plumbing',
                    urgency: IssueUrgencyChoice.high,
                    description: 'Repository failure handling check.',
                    photos: [XFile('leak.jpg')],
                  ),
                  compressPhoto: (_) async => Uint8List.fromList([1, 2, 3]),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Save draft');
      expect(find.text('Unable to save draft right now.'), findsOneWidget);
      expect(await repository.listDrafts(), isEmpty);

      repository.failSaveDraft = false;
      repository.failPublishDraft = true;
      await _tapText(tester, 'Post to Timeline');

      expect(find.text('Unable to publish draft right now.'), findsWidgets);
      expect(find.text('Draft saved'), findsOneWidget);
      final drafts = await repository.listDrafts();
      expect(drafts, hasLength(1));
      expect(store.photosForIssue(drafts.single.id), hasLength(1));

      repository.failPublishDraft = false;
      await _tapText(tester, 'Retry');
      expect(find.text('Report posted to Timeline.'), findsOneWidget);
      expect(await repository.listDrafts(), isEmpty);
      expect(store.issues[drafts.single.id]!.isDraft, isFalse);
    },
  );

  testWidgets(
    'saved draft in MockStore can be discovered via Resume notice, restored, and deleted',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.tenant);
      final repository = MockIssueRepository(store);

      final draft = await repository.saveDraft(
        const IssueDraftInput(
          unitId: 'unit-4b',
          title: 'Appliances: Fridge humming loudly',
          category: 'Appliances',
          urgency: Urgency.mid,
          description: 'Refrigerator compressor makes loud rattling noise.',
        ),
      );
      await repository.uploadPhoto(
        issueId: draft.id,
        bytes: Uint8List.fromList([1, 2, 3]),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: TenantLogIssueScreen(
              rentalLocation: (propertyId: 'Sunset Heights', unitId: 'unit-4b'),
              compressPhoto: (_) async => Uint8List.fromList([4, 5, 6]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('You have 1 saved draft.'), findsOneWidget);
      await _tapText(tester, 'Resume');

      expect(find.text('Appliances'), findsOneWidget);
      expect(
        find.text('Refrigerator compressor makes loud rattling noise.'),
        findsOneWidget,
      );
      expect(find.text('Optional | 1 of 3 added'), findsOneWidget);
      expect(find.text('Delete draft'), findsOneWidget);

      await _tapText(tester, 'Delete draft');

      expect(find.text('Draft deleted.'), findsOneWidget);
      expect(await repository.listDrafts(), isEmpty);
      expect(store.photoBytes, isEmpty);
    },
  );

  testWidgets(
    'tenant resolves linked unit automatically to save, reopen, and publish without manual unit selection',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.tenant);
      final repository = MockIssueRepository(store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: TenantLogIssueScreen(
              compressPhoto: (_) async => Uint8List.fromList([1, 2, 3]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Select property or unit'), findsNothing);

      await _tapText(tester, 'Select a category');
      await _tapText(tester, 'Plumbing');
      await _tapText(tester, 'High');
      await tester.enterText(
        find.byType(TextFormField),
        'Pipe under bathroom sink is leaking.',
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Save draft');

      expect(find.text('Draft saved.'), findsOneWidget);
      expect(
        find.text('Please select a property or unit before saving a draft.'),
        findsNothing,
      );

      final savedDrafts = await repository.listDrafts();
      expect(savedDrafts, hasLength(1));
      expect(savedDrafts.single.unitId, 'unit-4b');
      expect(savedDrafts.single.reportedBy, 'user-tenant-1');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: TenantLogIssueScreen(
              compressPhoto: (_) async => Uint8List.fromList([1, 2, 3]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('You have 1 saved draft.'), findsOneWidget);
      await _tapText(tester, 'Resume');

      expect(find.text('Plumbing'), findsOneWidget);
      expect(find.text('Pipe under bathroom sink is leaking.'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField),
        'Pipe under bathroom sink is leaking heavily.',
      );
      await tester.pumpAndSettle();
      await _tapText(tester, 'Save draft');
      expect(find.text('Draft saved.'), findsOneWidget);

      await _tapText(tester, 'Post to Timeline');
      expect(find.text('Report posted to Timeline.'), findsOneWidget);

      final published = store.issues[savedDrafts.single.id]!;
      expect(published.isDraft, isFalse);
      expect(published.unitId, 'unit-4b');
      expect(published.reportedBy, 'user-tenant-1');
    },
  );

  testWidgets(
    'tenant cannot create an issue for another tenant unit through adapter',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.tenant);
      final repository = MockIssueRepository(store);

      await expectLater(
        LogIssueRepositoryAdapter.saveDraft(repository, (
          propertyId: 'Green Valley Estates',
          unitId: 'unit-12a',
          category: 'Plumbing',
          urgency: IssueUrgencyChoice.high,
          description: 'Unauthorized unit write attempt.',
          photos: const [],
        ), isTenant: true),
        throwsA(isA<IssueAccessDeniedException>()),
      );
      expect(await repository.listDrafts(), isEmpty);
    },
  );

  testWidgets(
    'ensureMockRoleSession aligns tenant session and saves draft against linked unit',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.landlord);
      final repository = MockIssueRepository(store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                ensureMockRoleSession(
                  ProviderScope.containerOf(context, listen: false),
                  UserRole.tenant,
                );
                return const TenantLogIssueScreen();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(store.currentUser.role, UserRole.tenant);
      expect(store.currentUser.userId, 'user-tenant-1');
      expect(find.byType(TenantLogIssueScreen), findsOneWidget);
      expect(find.text('Select property or unit'), findsNothing);

      await _tapText(tester, 'Mid');
      await tester.enterText(
        find.byType(TextFormField),
        'Hallway light flickers at night.',
      );
      await tester.pumpAndSettle();
      await _tapText(tester, 'Save draft');

      expect(find.text('Draft saved.'), findsOneWidget);
      final drafts = await repository.listDrafts();
      expect(drafts, hasLength(1));
      expect(drafts.single.unitId, 'unit-4b');
    },
  );

  testWidgets(
    'tenant without a linked unit sees clear error and does not invent a unit',
    (tester) async {
      final base = MockStore.seeded(initialRole: UserRole.tenant);
      const unlinkedTenant = UserProfile(
        id: 'user-tenant-unlinked',
        role: UserRole.tenant,
        fullName: 'Alex Unlinked',
        email: 'alex.unlinked@tenanttrail.demo',
      );
      final store = MockStore(
        initialUserId: unlinkedTenant.id,
        profiles: {...base.profiles, unlinkedTenant.id: unlinkedTenant},
        units: base.units,
        unitMembers: base.unitMembers,
        issues: base.issues,
        initialIdCounter: 10,
        initialTicketCounter: 4,
      );
      final repository = MockIssueRepository(store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: const MaterialApp(home: TenantLogIssueScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Select property or unit'), findsNothing);
      expect(
        find.text('Your tenant account has no linked rental unit.'),
        findsOneWidget,
      );

      await _tapText(tester, 'Select a category');
      await _tapText(tester, 'Plumbing');
      await _tapText(tester, 'High');
      await tester.enterText(
        find.byType(TextFormField),
        'Sink drain is backed up.',
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Save draft');
      expect(
        find.text('Your tenant account has no linked rental unit.'),
        findsWidgets,
      );
      expect(
        find.text('Please select a property or unit before saving a draft.'),
        findsNothing,
      );
      expect(await repository.listDrafts(), isEmpty);

      ScaffoldMessenger.of(tester.element(find.byType(TextFormField)))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();

      await _tapText(tester, 'Post to Timeline');
      expect(
        find.text('Your tenant account has no linked rental unit.'),
        findsWidgets,
      );
      expect(await repository.listDrafts(), isEmpty);
    },
  );

  testWidgets(
    'landlord ProviderScope validates missing unit, category, urgency, and short description',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.landlord);
      final repository = MockIssueRepository(store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mockStoreProvider.overrideWithValue(store),
            issueRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                final container = ProviderScope.containerOf(
                  context,
                  listen: false,
                );
                return LandlordLogIssueScreen(
                  loadProperties: () async =>
                      _propertiesFromContainer(container),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Post to Timeline');
      expect(
        find.text('Review the highlighted fields before posting.'),
        findsOneWidget,
      );
      expect(find.text('Please select a property or unit.'), findsOneWidget);
      expect(find.text('Please select a category.'), findsOneWidget);
      expect(find.text('Please choose an urgency level.'), findsOneWidget);
      expect(
        find.text('Describe the issue in at least 10 characters.'),
        findsOneWidget,
      );
      expect(await repository.listDrafts(), isEmpty);

      await _tapText(tester, 'High');
      await tester.enterText(
        find.byType(TextFormField),
        'Roof leak above stairwell.',
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'Save draft');
      expect(
        find.text('Please select a property or unit before saving a draft.'),
        findsOneWidget,
      );
      expect(await repository.listDrafts(), isEmpty);

      ScaffoldMessenger.of(tester.element(find.byType(TextFormField)))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();

      await _tapText(tester, 'Post to Timeline');
      expect(find.text('Please select a property or unit.'), findsOneWidget);
    },
  );
}

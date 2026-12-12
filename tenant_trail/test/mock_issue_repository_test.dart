import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tenant_trail/backend/config/app_config.dart';
import 'package:tenant_trail/backend/data/mock/mock_issue_repository.dart';
import 'package:tenant_trail/backend/data/mock/mock_store.dart';
import 'package:tenant_trail/backend/models/enums.dart';
import 'package:tenant_trail/backend/models/issue.dart';
import 'package:tenant_trail/backend/models/issue_photo.dart';
import 'package:tenant_trail/backend/providers.dart';
import 'package:tenant_trail/backend/repositories/issue_repository.dart';
import 'package:tenant_trail/features/log_issue/data/evidence_photo_compressor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppConfig', () {
    test('defaults to mock mode and allows empty Supabase credentials', () {
      final config = AppConfig.fromEnvironment();
      expect(config.mode, BackendMode.mock);
      expect(config.isMock, isTrue);
      expect(config.isCloud, isFalse);
      expect(() => config.validateCloudConfig(), returnsNormally);
    });

    test('validates missing vs complete cloud configuration', () {
      const incomplete = AppConfig(
        mode: BackendMode.cloud,
        supabaseUrl: '',
        supabaseAnonKey: 'anon',
      );
      expect(incomplete.hasSupabaseConfig, isFalse);
      expect(() => incomplete.validateCloudConfig(), throwsStateError);

      const complete = AppConfig(
        mode: BackendMode.cloud,
        supabaseUrl: 'https://example.supabase.co',
        supabaseAnonKey: 'anon-key',
      );
      expect(complete.hasSupabaseConfig, isTrue);
      expect(() => complete.validateCloudConfig(), returnsNormally);
    });
  });

  group('Backend models & serialization', () {
    test('enums round-trip DB values and reject invalid values', () {
      for (final role in UserRole.values) {
        expect(UserRole.fromDb(role.dbValue), role);
      }
      for (final status in IssueStatus.values) {
        expect(IssueStatus.fromDb(status.dbValue), status);
      }
      for (final urgency in Urgency.values) {
        expect(Urgency.fromDb(urgency.dbValue), urgency);
      }
      expect(() => UserRole.fromDb('admin'), throwsArgumentError);
      expect(() => IssueStatus.fromDb('closed'), throwsArgumentError);
      expect(() => Urgency.fromDb('critical'), throwsArgumentError);
    });

    test('Issue and IssuePhoto parse snake_case JSON and joined relations', () {
      final created = DateTime.utc(2026, 4, 1, 10, 30);
      final updated = DateTime.utc(2026, 4, 1, 11, 0);

      final issue = Issue.fromJson({
        'id': 'issue-10',
        'ticket_no': 'TT-0010',
        'unit_id': 'unit-4b',
        'reported_by': 'user-tenant-1',
        'title': 'Plumbing: Leak under sink',
        'category': 'Plumbing',
        'urgency': 'high',
        'description': 'Water pooling inside the cabinet.',
        'status': 'in_progress',
        'is_draft': false,
        'created_at': created.toIso8601String(),
        'updated_at': updated.toIso8601String(),
        'units': {'unit_number': 'Unit 4B'},
        'profiles': {'full_name': 'Mark Torres', 'avatar_url': null},
        'issue_photos': [
          {
            'id': 'photo-1',
            'issue_id': 'issue-10',
            'storage_path': 'issue-photos/issue-10/photo-1.jpg',
            'uploaded_by': 'user-tenant-1',
            'created_at': created.toIso8601String(),
          },
        ],
      });

      expect(issue.id, 'issue-10');
      expect(issue.ticketNo, 'TT-0010');
      expect(issue.urgency, Urgency.high);
      expect(issue.status, IssueStatus.inProgress);
      expect(issue.unitNumber, 'Unit 4B');
      expect(issue.reporterName, 'Mark Torres');
      expect(issue.photos, hasLength(1));
      expect(issue.photos.single.bucketObjectPath, 'issue-10/photo-1.jpg');
      expect(
        IssuePhoto.buildStoragePath(issueId: 'issue-10', photoId: 'photo-1'),
        'issue-photos/issue-10/photo-1.jpg',
      );
      expect(
        IssuePhoto.buildObjectPath(issueId: 'issue-10', photoId: 'photo-1'),
        'issue-10/photo-1.jpg',
      );

      final encoded = issue.toJson();
      expect(encoded['unit_id'], 'unit-4b');
      expect(encoded['reported_by'], 'user-tenant-1');
      expect(encoded['status'], 'in_progress');
      expect(encoded['is_draft'], isFalse);
    });

    test('deriveIssueTitle formats concise non-empty titles', () {
      expect(
        deriveIssueTitle(
          category: 'Plumbing',
          description: 'Water is leaking steadily under the kitchen sink today',
        ),
        'Plumbing: Water is leaking steadily under the',
      );
      expect(
        deriveIssueTitle(category: 'Electrical', description: '   '),
        'Electrical Issue',
      );
      expect(
        deriveIssueTitle(category: null, description: 'Broken cabinet hinge'),
        'Broken cabinet hinge',
      );
      expect(
        deriveIssueTitle(category: null, description: ''),
        'Maintenance Draft',
      );
    });
  });

  group('ProviderContainer wiring', () {
    test('issueRepositoryProvider resolves MockIssueRepository by default', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final repository = container.read(issueRepositoryProvider);
      expect(repository, isA<MockIssueRepository>());
    });

    test('loadMockLandlordUnits returns >=2 units in mock mode and none in cloud mode', () {
      final mockContainer = ProviderContainer();
      addTearDown(mockContainer.dispose);
      ensureMockRoleSession(mockContainer, UserRole.landlord);
      final mockUnits = loadMockLandlordUnits(mockContainer);
      expect(mockUnits.length, greaterThanOrEqualTo(2));
      expect(
        mockUnits.map((u) => u.unitId),
        containsAll(['unit-4b', 'unit-12a', 'unit-1c']),
      );

      final cloudContainer = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(
              mode: BackendMode.cloud,
              supabaseUrl: 'https://example.supabase.co',
              supabaseAnonKey: 'anon-key',
            ),
          ),
        ],
      );
      addTearDown(cloudContainer.dispose);
      expect(loadMockLandlordUnits(cloudContainer), isEmpty);
    });
  });

  group('MockIssueRepository', () {
    late MockStore store;
    late MockIssueRepository repository;

    setUp(() {
      store = MockStore.seeded(initialRole: UserRole.tenant);
      repository = MockIssueRepository(store);
    });

    test('creates, updates, lists, publishes, and cleans up drafts', () async {
      final created = await repository.saveDraft(
        const IssueDraftInput(
          unitId: 'unit-4b',
          title: 'Plumbing: Dripping faucet',
          category: 'Plumbing',
          urgency: Urgency.low,
          description: 'Short',
        ),
      );

      expect(created.isDraft, isTrue);
      expect(created.ticketNo, isEmpty);
      expect(created.reportedBy, 'user-tenant-1');

      final updated = await repository.saveDraft(
        IssueDraftInput(
          issueId: created.id,
          unitId: 'unit-4b',
          title: 'Plumbing: Dripping kitchen faucet',
          category: 'Plumbing',
          urgency: Urgency.mid,
          description: 'Kitchen faucet drips constantly even when closed.',
        ),
      );

      expect(updated.id, created.id);
      expect(updated.createdAt, created.createdAt);
      expect(updated.urgency, Urgency.mid);

      final authorDrafts = await repository.listDrafts();
      expect(authorDrafts.map((d) => d.id), [created.id]);

      final timelineBefore = await repository.listTimelineIssues();
      expect(timelineBefore.any((i) => i.id == created.id), isFalse);

      store.currentUser = store.users['user-landlord-1']!;
      expect(await repository.listDrafts(), isEmpty);
      await expectLater(
        repository.publishDraft(created.id),
        throwsA(isA<IssueAccessDeniedException>()),
      );
      await expectLater(
        repository.deleteDraft(created.id),
        throwsA(isA<IssueAccessDeniedException>()),
      );

      store.currentUser = store.users['user-tenant-1']!;
      final published = await repository.publishDraft(created.id);
      expect(published.isDraft, isFalse);
      expect(published.ticketNo, startsWith('TT-'));
      expect(published.status, IssueStatus.reported);
      expect(await repository.listDrafts(), isEmpty);

      final timelineAfter = await repository.listTimelineIssues();
      expect(timelineAfter.any((i) => i.id == created.id), isTrue);

      await expectLater(
        repository.publishDraft(created.id),
        throwsA(isA<IssueValidationException>()),
      );
      await expectLater(
        repository.deleteDraft(created.id),
        throwsA(isA<IssueAccessDeniedException>()),
      );
    });

    test(
      'rejects invalid unit access, empty unitId, and incomplete publish',
      () async {
        await expectLater(
          repository.saveDraft(
            const IssueDraftInput(
              unitId: '   ',
              title: 'Plumbing Issue',
              category: 'Plumbing',
              urgency: Urgency.low,
              description: 'Missing unit.',
            ),
          ),
          throwsA(isA<IssueValidationException>()),
        );

        await expectLater(
          repository.saveDraft(
            const IssueDraftInput(
              unitId: 'unit-12a',
              title: 'Electrical: Faulty switch',
              category: 'Electrical',
              urgency: Urgency.high,
              description: 'Switch sparks when flipped.',
            ),
          ),
          throwsA(isA<IssueAccessDeniedException>()),
        );

        final incomplete = await repository.saveDraft(
          const IssueDraftInput(
            unitId: 'unit-4b',
            title: 'Plumbing Issue',
            category: 'Plumbing',
            urgency: Urgency.low,
            description: 'Too short',
          ),
        );
        await expectLater(
          repository.publishDraft(incomplete.id),
          throwsA(isA<IssueValidationException>()),
        );
      },
    );

    test('uploads, caps at 3, signs, lists, and deletes photos with storage cleanup', () async {
      final draft = await repository.saveDraft(
        const IssueDraftInput(
          unitId: 'unit-4b',
          title: 'Water Leakage: Ceiling stain',
          category: 'Water Leakage',
          urgency: Urgency.high,
          description: 'Water stain spreading on bathroom ceiling.',
        ),
      );

      await expectLater(
        repository.uploadPhoto(issueId: draft.id, bytes: Uint8List(0)),
        throwsA(isA<IssueValidationException>()),
      );
      await expectLater(
        repository.uploadPhoto(
          issueId: 'non-existent-issue',
          bytes: Uint8List.fromList([1]),
        ),
        throwsA(isA<IssueNotFoundException>()),
      );

      final sampleBytes = Uint8List.fromList([1, 2, 3, 4, 5]);
      final photo1 = await repository.uploadPhoto(
        issueId: draft.id,
        bytes: sampleBytes,
      );
      final photo2 = await repository.uploadPhoto(
        issueId: draft.id,
        bytes: sampleBytes,
      );
      final photo3 = await repository.uploadPhoto(
        issueId: draft.id,
        bytes: sampleBytes,
      );

      expect(photo1.storagePath, 'issue-photos/${draft.id}/${photo1.id}.jpg');
      expect(photo1.issueId, draft.id);
      expect(photo1.uploadedBy, 'user-tenant-1');
      expect(photo1.signedUrl, 'mock://signed/${photo1.storagePath}');
      expect(store.photoBytes.containsKey(photo1.storagePath), isTrue);

      final signedUrl = await repository.getSignedPhotoUrl(
        photo1.storagePath,
        expiresIn: const Duration(minutes: 30),
      );
      expect(signedUrl, 'mock://signed/${photo1.storagePath}?expires=1800');

      final unsignedList = await repository.listIssuePhotos(
        draft.id,
        withSignedUrls: false,
      );
      expect(unsignedList, hasLength(3));
      expect(unsignedList.every((p) => p.signedUrl == null), isTrue);

      final signedList = await repository.listIssuePhotos(
        draft.id,
        withSignedUrls: true,
      );
      expect(signedList, hasLength(3));
      expect(signedList.every((p) => p.signedUrl != null), isTrue);

      await expectLater(
        repository.uploadPhoto(issueId: draft.id, bytes: sampleBytes),
        throwsA(isA<IssueValidationException>()),
      );

      await repository.deletePhoto(issueId: draft.id, photoId: photo2.id);
      expect(store.photos.containsKey(photo2.id), isFalse);
      expect(store.photoBytes.containsKey(photo2.storagePath), isFalse);
      await expectLater(
        repository.getSignedPhotoUrl(photo2.storagePath),
        throwsA(isA<IssueNotFoundException>()),
      );
      await expectLater(
        repository.deletePhoto(issueId: draft.id, photoId: photo2.id),
        throwsA(isA<IssueNotFoundException>()),
      );

      store.currentUser = store.users['user-tenant-2']!;
      await expectLater(
        repository.listIssuePhotos(draft.id),
        throwsA(isA<IssueAccessDeniedException>()),
      );
      await expectLater(
        repository.getSignedPhotoUrl(photo1.storagePath),
        throwsA(isA<IssueAccessDeniedException>()),
      );
      await expectLater(
        repository.uploadPhoto(issueId: draft.id, bytes: sampleBytes),
        throwsA(isA<IssueAccessDeniedException>()),
      );

      store.currentUser = store.users['user-tenant-1']!;
      await repository.deleteDraft(draft.id);
      expect(store.issues.containsKey(draft.id), isFalse);
      expect(store.photos.containsKey(photo1.id), isFalse);
      expect(store.photos.containsKey(photo3.id), isFalse);
      expect(store.photoBytes, isEmpty);
    });

    test('prevents deleting photos after issue is published', () async {
      final draft = await repository.saveDraft(
        const IssueDraftInput(
          unitId: 'unit-4b',
          title: 'Plumbing: Valve leak',
          category: 'Plumbing',
          urgency: Urgency.mid,
          description: 'Shutoff valve drips when turned.',
        ),
      );
      final photo = await repository.uploadPhoto(
        issueId: draft.id,
        bytes: Uint8List.fromList([1, 2, 3]),
      );
      await repository.publishDraft(draft.id);

      await expectLater(
        repository.deletePhoto(issueId: draft.id, photoId: photo.id),
        throwsA(isA<IssueAccessDeniedException>()),
      );
    });

    test(
      'enforces role-scoped timeline filtering, search, and pagination',
      () async {
        final tenant1Issues = await repository.listTimelineIssues();
        expect(tenant1Issues.map((i) => i.id), ['issue-1', 'issue-3']);

        store.currentUser = store.users['user-tenant-2']!;
        final tenant2Issues = await repository.listTimelineIssues();
        expect(tenant2Issues.map((i) => i.id), ['issue-2']);

        store.currentUser = store.users['user-landlord-1']!;
        final allLandlord = await repository.listTimelineIssues();
        expect(allLandlord.map((i) => i.id), ['issue-1', 'issue-2', 'issue-3']);

        final acknowledged = await repository.listTimelineIssues(
          status: IssueStatus.acknowledged,
        );
        expect(acknowledged.map((i) => i.id), ['issue-2']);

        final byReporter = await repository.listTimelineIssues(
          searchQuery: 'Mark',
        );
        expect(byReporter.map((i) => i.id), ['issue-1']);

        final byUnit = await repository.listTimelineIssues(
          searchQuery: 'Unit 12A',
        );
        expect(byUnit.map((i) => i.id), ['issue-2']);

        final byDescription = await repository.listTimelineIssues(
          searchQuery: 'dimmer',
        );
        expect(byDescription.map((i) => i.id), ['issue-3']);

        final page0 = await repository.listTimelineIssues(page: 0, pageSize: 2);
        final page1 = await repository.listTimelineIssues(page: 1, pageSize: 2);
        final page2 = await repository.listTimelineIssues(page: 2, pageSize: 2);
        expect(page0.map((i) => i.id), ['issue-1', 'issue-2']);
        expect(page1.map((i) => i.id), ['issue-3']);
        expect(page2, isEmpty);
      },
    );

    test(
      'resolves linked unit ID only for tenants with an active unit',
      () async {
        expect(await repository.getTenantUnitId(), 'unit-4b');

        store.currentUser = store.users['user-tenant-2']!;
        expect(await repository.getTenantUnitId(), 'unit-12a');

        store.currentUser = store.users['user-landlord-1']!;
        expect(await repository.getTenantUnitId(), isNull);

        store.currentUser = const MockUserSession(
          userId: 'user-tenant-unlinked',
          role: UserRole.tenant,
          fullName: 'Unlinked Tenant',
        );
        expect(await repository.getTenantUnitId(), isNull);
      },
    );

    test('compressEvidencePhoto surfaces PhotoCompressionException on invalid input', () async {
      await expectLater(
        compressEvidencePhoto(XFile('missing_nonexistent_image.jpg')),
        throwsA(isA<PhotoCompressionException>()),
      );
    });
  });
}

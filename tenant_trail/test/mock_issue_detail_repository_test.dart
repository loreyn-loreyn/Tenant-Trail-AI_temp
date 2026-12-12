import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_trail/backend/data/mock/mock_issue_detail_repository.dart';
import 'package:tenant_trail/backend/data/mock/mock_store.dart';
import 'package:tenant_trail/backend/models/enums.dart';
import 'package:tenant_trail/backend/repositories/issue_repository.dart';

void main() {
  const landlordId = 'user-landlord-1';
  const tenantId = 'user-tenant-1';
  const otherTenantId = 'user-tenant-2';

  late MockStore store;
  late MockIssueDetailRepository repo;

  final start = DateTime.now().add(const Duration(days: 1));
  final end = start.add(const Duration(hours: 2));

  void signInAs(String userId) => store.setCurrentUserId(userId);

  Future<List<IssueEventType>> eventTypes(String issueId) async => [
    for (final e in (await repo.getIssueDetail(issueId)).events) e.type,
  ];

  Future<IssueStatus> statusOf(String issueId) async =>
      (await repo.getIssueDetail(issueId)).issue.status;

  setUp(() {
    store = MockStore.seeded(initialUserId: landlordId);
    repo = MockIssueDetailRepository(store);
  });

  tearDown(() => store.dispose());

  group('changeStatus', () {
    test('landlord acknowledges a reported issue', () async {
      final issue = await repo.changeStatus(
        'issue-1',
        IssueStatus.acknowledged,
      );

      expect(issue.status, IssueStatus.acknowledged);
      expect(await eventTypes('issue-1'), [
        IssueEventType.reported,
        IssueEventType.acknowledged,
        IssueEventType.responsibilityConfirmed,
      ]);
    });

    test('landlord declines a reported issue', () async {
      final issue = await repo.changeStatus('issue-1', IssueStatus.declined);

      expect(issue.status, IssueStatus.declined);
      expect((await eventTypes('issue-1')).last, IssueEventType.declined);
    });

    test('a tenant cannot change the status', () async {
      signInAs(tenantId);

      await expectLater(
        repo.changeStatus('issue-1', IssueStatus.acknowledged),
        throwsA(isA<IssueAccessDeniedException>()),
      );
      expect(await statusOf('issue-1'), IssueStatus.reported);
    });

    test('blocks transitions that are not allowed', () async {
      await expectLater(
        repo.changeStatus('issue-1', IssueStatus.resolved),
        throwsA(isA<IssueValidationException>()),
      );
      await expectLater(
        repo.changeStatus('issue-2', IssueStatus.inProgress),
        throwsA(isA<IssueValidationException>()),
      );
    });

    test('an unknown issue is not found', () async {
      await expectLater(
        repo.changeStatus('nope', IssueStatus.acknowledged),
        throwsA(isA<IssueNotFoundException>()),
      );
    });
  });

  group('schedule', () {
    test('landlord proposes a time on an acknowledged issue', () async {
      final schedule = await repo.proposeSchedule(
        issueId: 'issue-2',
        startsAt: start,
        endsAt: end,
      );

      expect(schedule.status, ScheduleStatus.proposed);
      expect(schedule.proposedBy, landlordId);
      expect(await statusOf('issue-2'), IssueStatus.scheduled);
      expect((await eventTypes('issue-2')).last, IssueEventType.scheduled);
    });

    test('cannot propose a time before the issue is acknowledged', () async {
      await expectLater(
        repo.proposeSchedule(issueId: 'issue-1', startsAt: start, endsAt: end),
        throwsA(isA<IssueValidationException>()),
      );
    });

    test('the end time must be after the start time', () async {
      await expectLater(
        repo.proposeSchedule(issueId: 'issue-2', startsAt: end, endsAt: start),
        throwsA(isA<IssueValidationException>()),
      );
    });

    test('a tenant cannot propose a time', () async {
      signInAs(otherTenantId);

      await expectLater(
        repo.proposeSchedule(issueId: 'issue-2', startsAt: start, endsAt: end),
        throwsA(isA<IssueAccessDeniedException>()),
      );
    });

    test('the person who proposed cannot confirm', () async {
      await repo.proposeSchedule(
        issueId: 'issue-2',
        startsAt: start,
        endsAt: end,
      );

      await expectLater(
        repo.confirmSchedule('issue-2'),
        throwsA(isA<IssueAccessDeniedException>()),
      );
    });

    test('the other person confirms and work goes in progress', () async {
      await repo.proposeSchedule(
        issueId: 'issue-2',
        startsAt: start,
        endsAt: end,
      );
      signInAs(otherTenantId);

      final schedule = await repo.confirmSchedule('issue-2');

      expect(schedule.status, ScheduleStatus.confirmed);
      expect(await statusOf('issue-2'), IssueStatus.inProgress);
      expect(
        (await eventTypes('issue-2'))
            .sublist((await eventTypes('issue-2')).length - 2),
        [IssueEventType.scheduleConfirmed, IssueEventType.inProgress],
      );
    });

    test('nothing to confirm when no time was proposed', () async {
      signInAs(otherTenantId);

      await expectLater(
        repo.confirmSchedule('issue-2'),
        throwsA(isA<IssueValidationException>()),
      );
    });

    test('a tenant from another unit cannot confirm', () async {
      await repo.proposeSchedule(
        issueId: 'issue-2',
        startsAt: start,
        endsAt: end,
      );
      signInAs(tenantId);

      await expectLater(
        repo.confirmSchedule('issue-2'),
        throwsA(isA<IssueAccessDeniedException>()),
      );
    });

    test('reschedule request keeps the issue scheduled', () async {
      await repo.proposeSchedule(
        issueId: 'issue-2',
        startsAt: start,
        endsAt: end,
      );
      signInAs(otherTenantId);

      final schedule = await repo.requestReschedule(
        'issue-2',
        message: 'After 2 PM please',
      );

      expect(schedule.status, ScheduleStatus.rescheduleRequested);
      expect(await statusOf('issue-2'), IssueStatus.scheduled);

      final detail = await repo.getIssueDetail('issue-2');
      expect(detail.events.last.type, IssueEventType.rescheduleRequested);
      expect(detail.events.last.message, 'After 2 PM please');
    });

    test(
      'landlord can propose a new time after a reschedule request',
      () async {
        await repo.proposeSchedule(
          issueId: 'issue-2',
          startsAt: start,
          endsAt: end,
        );
        signInAs(otherTenantId);
        await repo.requestReschedule('issue-2');
        signInAs(landlordId);

        final schedule = await repo.proposeSchedule(
          issueId: 'issue-2',
          startsAt: start.add(const Duration(days: 1)),
          endsAt: end.add(const Duration(days: 1)),
        );

        expect(schedule.status, ScheduleStatus.proposed);
        expect(await statusOf('issue-2'), IssueStatus.scheduled);
      },
    );
  });

  test('full flow: reported to resolved', () async {
    await repo.changeStatus('issue-1', IssueStatus.acknowledged);
    await repo.proposeSchedule(
      issueId: 'issue-1',
      startsAt: start,
      endsAt: end,
    );
    signInAs(tenantId);
    await repo.confirmSchedule('issue-1');
    signInAs(landlordId);
    await repo.changeStatus('issue-1', IssueStatus.resolved);

    expect(await statusOf('issue-1'), IssueStatus.resolved);
    expect(await eventTypes('issue-1'), [
      IssueEventType.reported,
      IssueEventType.acknowledged,
      IssueEventType.responsibilityConfirmed,
      IssueEventType.scheduled,
      IssueEventType.scheduleConfirmed,
      IssueEventType.inProgress,
      IssueEventType.resolved,
    ]);
  });

  group('notes', () {
    test('someone in the unit adds a note', () async {
      signInAs(tenantId);

      final note = await repo.addNote(
        issueId: 'issue-1',
        body: '  Water is spreading  ',
      );

      expect(note.body, 'Water is spreading');
      expect(note.authorId, tenantId);
      expect(note.byLandlord, isFalse);
      expect((await repo.getIssueDetail('issue-1')).notes, hasLength(1));
    });

    test('the landlord can add a note', () async {
      final note = await repo.addNote(issueId: 'issue-1', body: 'On my way');

      expect(note.byLandlord, isTrue);
    });

    test('an empty note is rejected', () async {
      await expectLater(
        repo.addNote(issueId: 'issue-1', body: '   '),
        throwsA(isA<IssueValidationException>()),
      );
    });

    test('people outside the unit cannot read or add notes', () async {
      signInAs(otherTenantId);

      await expectLater(
        repo.getIssueDetail('issue-1'),
        throwsA(isA<IssueAccessDeniedException>()),
      );
      await expectLater(
        repo.addNote(issueId: 'issue-1', body: 'Hello'),
        throwsA(isA<IssueAccessDeniedException>()),
      );
    });

    test(
      'watchNotes emits the list now and again when a note is added',
      () async {
        signInAs(tenantId);
        final lengths = <int>[];
        final subscription = repo
            .watchNotes('issue-1')
            .listen((notes) => lengths.add(notes.length));

        await pumpEventQueue();
        await repo.addNote(issueId: 'issue-1', body: 'Hello');
        await pumpEventQueue();
        await subscription.cancel();

        expect(lengths, [0, 1]);
      },
    );
  });
}

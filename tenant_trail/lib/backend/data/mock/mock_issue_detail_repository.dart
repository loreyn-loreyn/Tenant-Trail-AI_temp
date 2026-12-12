import 'dart:async';

import '../../models/enums.dart';
import '../../models/issue.dart';
import '../../models/issue_detail_data.dart';
import '../../models/issue_note.dart';
import '../../models/issue_schedule.dart';
import '../../repositories/issue_detail_repository.dart';
import '../../repositories/issue_repository.dart';
import 'mock_store.dart';

class MockIssueDetailRepository implements IssueDetailRepository {
  MockIssueDetailRepository(this._store);

  final MockStore _store;

  MockUserSession get _user {
    try {
      return _store.currentUser;
    } on StateError {
      throw const IssueAccessDeniedException('Not signed in.');
    }
  }

  Issue _loadIssue(String issueId) {
    final issue = _store.issues[issueId];
    if (issue == null || issue.isDraft) throw const IssueNotFoundException();
    if (!_store.canReadIssue(_user, issue)) {
      throw const IssueAccessDeniedException();
    }
    return issue;
  }

  void _requireLandlord(MockUserSession user) {
    if (user.role != UserRole.landlord) {
      throw const IssueAccessDeniedException('Only the landlord can do this.');
    }
  }

  Issue _setStatus(Issue issue, IssueStatus status) {
    final updated = issue.copyWith(
      status: status,
      updatedAt: DateTime.now().toUtc(),
    );
    _store.issues[issue.id] = updated;
    return updated;
  }

  @override
  Future<IssueDetailData> getIssueDetail(String issueId) async {
    final issue = _loadIssue(issueId);
    return IssueDetailData(
      issue: issue.copyWith(photos: _store.photosForIssue(issueId)),
      events: _store.eventsForIssue(issueId),
      notes: _store.notesForIssue(issueId),
      schedule: _store.schedules[issueId],
    );
  }

  @override
  Future<Issue> changeStatus(String issueId, IssueStatus to) async {
    final user = _user;
    final issue = _loadIssue(issueId);
    _requireLandlord(user);

    final allowed = switch ((issue.status, to)) {
      (IssueStatus.reported, IssueStatus.acknowledged) => true,
      (IssueStatus.reported, IssueStatus.declined) => true,
      (IssueStatus.inProgress, IssueStatus.resolved) => true,
      _ => false,
    };
    if (!allowed) {
      throw IssueValidationException(
        'Cannot change status from ${issue.status.name} to ${to.name}.',
      );
    }

    final updated = _setStatus(issue, to);
    _store.addEvent(issueId, _eventTypeFor(to), user.userId);
    if (to == IssueStatus.acknowledged) {
      _store.addEvent(
        issueId,
        IssueEventType.responsibilityConfirmed,
        user.userId,
      );
    }
    return updated;
  }

  IssueEventType _eventTypeFor(IssueStatus status) => switch (status) {
    IssueStatus.reported => IssueEventType.reported,
    IssueStatus.acknowledged => IssueEventType.acknowledged,
    IssueStatus.scheduled => IssueEventType.scheduled,
    IssueStatus.inProgress => IssueEventType.inProgress,
    IssueStatus.resolved => IssueEventType.resolved,
    IssueStatus.declined => IssueEventType.declined,
  };

  @override
  Future<IssueSchedule> proposeSchedule({
    required String issueId,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async {
    final user = _user;
    final issue = _loadIssue(issueId);
    _requireLandlord(user);

    if (issue.status != IssueStatus.acknowledged &&
        issue.status != IssueStatus.scheduled) {
      throw const IssueValidationException(
        'A time can only be proposed after the issue is acknowledged.',
      );
    }
    if (!endsAt.isAfter(startsAt)) {
      throw const IssueValidationException(
        'The end time must be after the start time.',
      );
    }

    final now = DateTime.now().toUtc();
    final existing = _store.schedules[issueId];
    final schedule = IssueSchedule(
      id: existing?.id ?? _store.nextId('schedule'),
      issueId: issueId,
      startsAt: startsAt,
      endsAt: endsAt,
      proposedBy: user.userId,
      status: ScheduleStatus.proposed,
      updatedAt: now,
    );
    _store.schedules[issueId] = schedule;
    _setStatus(issue, IssueStatus.scheduled);
    _store.addEvent(issueId, IssueEventType.scheduled, user.userId);
    return schedule;
  }

  IssueSchedule _requireAnswerableSchedule(MockUserSession user, Issue issue) {
    final schedule = _store.schedules[issue.id];
    if (schedule == null ||
        issue.status != IssueStatus.scheduled ||
        schedule.status != ScheduleStatus.proposed) {
      throw const IssueValidationException('There is no proposed time.');
    }
    if (schedule.proposedBy == user.userId) {
      throw const IssueAccessDeniedException(
        'The other person has to answer the proposed time.',
      );
    }
    return schedule;
  }

  @override
  Future<IssueSchedule> confirmSchedule(String issueId) async {
    final user = _user;
    final issue = _loadIssue(issueId);
    final schedule = _requireAnswerableSchedule(user, issue);

    final confirmed = schedule.copyWith(
      status: ScheduleStatus.confirmed,
      updatedAt: DateTime.now().toUtc(),
    );
    _store.schedules[issueId] = confirmed;
    _setStatus(issue, IssueStatus.inProgress);
    _store.addEvent(issueId, IssueEventType.scheduleConfirmed, user.userId);
    _store.addEvent(issueId, IssueEventType.inProgress, user.userId);
    return confirmed;
  }

  @override
  Future<IssueSchedule> requestReschedule(
    String issueId, {
    String? message,
  }) async {
    final user = _user;
    final issue = _loadIssue(issueId);
    final schedule = _requireAnswerableSchedule(user, issue);

    final requested = schedule.copyWith(
      status: ScheduleStatus.rescheduleRequested,
      updatedAt: DateTime.now().toUtc(),
    );
    _store.schedules[issueId] = requested;
    final text = message?.trim();
    _store.addEvent(
      issueId,
      IssueEventType.rescheduleRequested,
      user.userId,
      message: (text == null || text.isEmpty) ? null : text,
    );
    return requested;
  }

  @override
  Future<IssueNote> addNote({
    required String issueId,
    required String body,
  }) async {
    final user = _user;
    _loadIssue(issueId);

    final text = body.trim();
    if (text.isEmpty) {
      throw const IssueValidationException('A note cannot be empty.');
    }

    final note = IssueNote(
      id: _store.nextId('note'),
      issueId: issueId,
      authorId: user.userId,
      authorName: user.fullName,
      authorRole: user.role,
      body: text,
      createdAt: DateTime.now().toUtc(),
    );
    _store.notes[note.id] = note;
    _store.notifyNotesChanged(issueId);
    return note;
  }

  @override
  Stream<List<IssueNote>> watchNotes(String issueId) {
    late final StreamController<List<IssueNote>> controller;
    StreamSubscription<String>? subscription;

    controller = StreamController<List<IssueNote>>(
      onListen: () {
        try {
          _loadIssue(issueId);
        } catch (error) {
          controller.addError(error);
          controller.close();
          return;
        }
        subscription = _store.noteChanges.listen((changedIssueId) {
          if (changedIssueId == issueId) {
            controller.add(_store.notesForIssue(issueId));
          }
        });
        controller.add(_store.notesForIssue(issueId));
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }
}

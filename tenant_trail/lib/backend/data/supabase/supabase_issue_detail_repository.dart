import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/enums.dart';
import '../../models/issue.dart';
import '../../models/issue_detail_data.dart';
import '../../models/issue_event.dart';
import '../../models/issue_note.dart';
import '../../models/issue_schedule.dart';
import '../../repositories/issue_detail_repository.dart';
import '../../repositories/issue_repository.dart';

class SupabaseIssueDetailRepository implements IssueDetailRepository {
  SupabaseIssueDetailRepository(this._client, this._issues);

  static const _issueSelect =
      '*, units(unit_number), profiles:reported_by(full_name, avatar_url)';
  static const _eventSelect = '*, profiles:actor_id(full_name, role)';
  static const _noteSelect = '*, profiles:author_id(full_name, role)';

  final SupabaseClient _client;

  final IssueRepository _issues;

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      throw const IssueAccessDeniedException(
        'You must be signed in to view issues.',
      );
    }
    return userId;
  }

  Never _fail(PostgrestException error) {
    final match = RegExp(
      r'^([A-Z_]+):\s*(.*)$',
      dotAll: true,
    ).firstMatch(error.message);
    final code = match?.group(1);
    final text = match?.group(2) ?? error.message;

    switch (code) {
      case 'ISSUE_NOT_FOUND':
        throw IssueNotFoundException(text);
      case 'NOT_LANDLORD':
      case 'SAME_PARTY':
      case 'UNAUTHENTICATED':
        throw IssueAccessDeniedException(text);
      case 'INVALID_TRANSITION':
      case 'INVALID_TIME_RANGE':
      case 'NOTHING_TO_CONFIRM':
      case 'NOTHING_TO_RESCHEDULE':
        throw IssueValidationException(text);
    }
    if (error.code == '42501') {
      throw const IssueAccessDeniedException();
    }
    throw IssueRepositoryException(error.message);
  }

  Map<String, dynamic> _asRow(dynamic result) {
    if (result is List) {
      if (result.isEmpty) {
        throw const IssueRepositoryException('The server returned no data.');
      }
      return Map<String, dynamic>.from(result.first as Map);
    }
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Issue> _fetchIssue(String issueId) async {
    try {
      final row = await _client
          .from('issues')
          .select(_issueSelect)
          .eq('id', issueId)
          .eq('is_draft', false)
          .maybeSingle();
      if (row == null) throw const IssueNotFoundException();
      final photos = await _issues.listIssuePhotos(issueId);
      return Issue.fromJson(row).copyWith(photos: photos);
    } on PostgrestException catch (error) {
      _fail(error);
    }
  }

  Future<List<IssueEvent>> _fetchEvents(String issueId) async {
    try {
      final rows = await _client
          .from('issue_events')
          .select(_eventSelect)
          .eq('issue_id', issueId)
          .order('created_at', ascending: true);
      return [for (final row in rows) IssueEvent.fromJson(row)];
    } on PostgrestException catch (error) {
      _fail(error);
    }
  }

  Future<List<IssueNote>> _fetchNotes(String issueId) async {
    try {
      final rows = await _client
          .from('issue_notes')
          .select(_noteSelect)
          .eq('issue_id', issueId)
          .order('created_at', ascending: true);
      return [for (final row in rows) IssueNote.fromJson(row)];
    } on PostgrestException catch (error) {
      _fail(error);
    }
  }

  Future<IssueSchedule?> _fetchSchedule(String issueId) async {
    try {
      final row = await _client
          .from('schedules')
          .select()
          .eq('issue_id', issueId)
          .maybeSingle();
      return row == null ? null : IssueSchedule.fromJson(row);
    } on PostgrestException catch (error) {
      _fail(error);
    }
  }

  @override
  Future<IssueDetailData> getIssueDetail(String issueId) async {
    _requireUserId();
    final issue = await _fetchIssue(issueId);
    final events = await _fetchEvents(issueId);
    final notes = await _fetchNotes(issueId);
    final schedule = await _fetchSchedule(issueId);
    return IssueDetailData(
      issue: issue,
      events: events,
      notes: notes,
      schedule: schedule,
    );
  }

  @override
  Future<Issue> changeStatus(String issueId, IssueStatus to) async {
    _requireUserId();
    try {
      await _client.rpc(
        'transition_issue_status',
        params: {'p_issue_id': issueId, 'p_new_status': to.dbValue},
      );
    } on PostgrestException catch (error) {
      _fail(error);
    }
    return _fetchIssue(issueId);
  }

  @override
  Future<IssueSchedule> proposeSchedule({
    required String issueId,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async {
    _requireUserId();
    try {
      final result = await _client.rpc(
        'propose_schedule',
        params: {
          'p_issue_id': issueId,
          'p_starts_at': startsAt.toUtc().toIso8601String(),
          'p_ends_at': endsAt.toUtc().toIso8601String(),
        },
      );
      return IssueSchedule.fromJson(_asRow(result));
    } on PostgrestException catch (error) {
      _fail(error);
    }
  }

  @override
  Future<IssueSchedule> confirmSchedule(String issueId) async {
    _requireUserId();
    try {
      final result = await _client.rpc(
        'confirm_schedule',
        params: {'p_issue_id': issueId},
      );
      return IssueSchedule.fromJson(_asRow(result));
    } on PostgrestException catch (error) {
      _fail(error);
    }
  }

  @override
  Future<IssueSchedule> requestReschedule(
    String issueId, {
    String? message,
  }) async {
    _requireUserId();
    try {
      final result = await _client.rpc(
        'request_reschedule',
        params: {'p_issue_id': issueId, 'p_message': message},
      );
      return IssueSchedule.fromJson(_asRow(result));
    } on PostgrestException catch (error) {
      _fail(error);
    }
  }

  @override
  Future<IssueNote> addNote({
    required String issueId,
    required String body,
  }) async {
    final userId = _requireUserId();
    final text = body.trim();
    if (text.isEmpty) {
      throw const IssueValidationException('A note cannot be empty.');
    }
    try {
      final row = await _client
          .from('issue_notes')
          .insert({'issue_id': issueId, 'author_id': userId, 'body': text})
          .select(_noteSelect)
          .single();
      return IssueNote.fromJson(row);
    } on PostgrestException catch (error) {
      _fail(error);
    }
  }

  @override
  Stream<List<IssueNote>> watchNotes(String issueId) async* {
    _requireUserId();
    yield await _fetchNotes(issueId);
    yield* _client
        .from('issue_notes')
        .stream(primaryKey: ['id'])
        .eq('issue_id', issueId)
        .asyncMap((_) => _fetchNotes(issueId));
  }
}

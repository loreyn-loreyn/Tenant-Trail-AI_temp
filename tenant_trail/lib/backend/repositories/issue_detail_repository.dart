import '../models/enums.dart';
import '../models/issue.dart';
import '../models/issue_detail_data.dart';
import '../models/issue_note.dart';
import '../models/issue_schedule.dart';

abstract interface class IssueDetailRepository {
  Future<IssueDetailData> getIssueDetail(String issueId);

  Future<Issue> changeStatus(String issueId, IssueStatus to);

  Future<IssueSchedule> proposeSchedule({
    required String issueId,
    required DateTime startsAt,
    required DateTime endsAt,
  });

  Future<IssueSchedule> confirmSchedule(String issueId);

  Future<IssueSchedule> requestReschedule(String issueId, {String? message});

  Future<IssueNote> addNote({required String issueId, required String body});

  Stream<List<IssueNote>> watchNotes(String issueId);
}

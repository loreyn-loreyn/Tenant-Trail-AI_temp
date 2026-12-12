import 'issue.dart';
import 'issue_event.dart';
import 'issue_note.dart';
import 'issue_photo.dart';
import 'issue_schedule.dart';

class IssueDetailData {
  IssueDetailData({
    required this.issue,
    List<IssueEvent> events = const [],
    List<IssueNote> notes = const [],
    this.schedule,
  }) : events = List.unmodifiable(events),
       notes = List.unmodifiable(notes);

  final Issue issue;

  final List<IssueEvent> events;

  final List<IssueNote> notes;
  final IssueSchedule? schedule;

  List<IssuePhoto> get photos => issue.photos;

  IssueDetailData copyWith({
    Issue? issue,
    List<IssueEvent>? events,
    List<IssueNote>? notes,
    IssueSchedule? schedule,
    bool clearSchedule = false,
  }) => IssueDetailData(
    issue: issue ?? this.issue,
    events: events ?? this.events,
    notes: notes ?? this.notes,
    schedule: clearSchedule ? null : (schedule ?? this.schedule),
  );
}

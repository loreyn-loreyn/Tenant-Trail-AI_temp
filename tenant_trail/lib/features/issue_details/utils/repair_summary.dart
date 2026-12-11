import '../../../backend/models/issue_detail_data.dart';
import '../../../backend/models/issue_note.dart';

final _action = RegExp(
  r'\b(booked|scheduled|ordered|installed|replaced|repaired|fixed|inspected|arrived|confirmed|waiting|needs|will|tomorrow)\b',
  caseSensitive: false,
);

/// Selects an original note, favoring recent notes with an action or outcome.
IssueNote? selectRepairSummaryNote(IssueDetailData detail) {
  IssueNote? latest;
  for (final note in detail.notes.reversed.take(5)) {
    if (note.body.trim().isEmpty) continue;
    latest ??= note;
    if (_action.hasMatch(note.body)) return note;
  }
  return latest;
}

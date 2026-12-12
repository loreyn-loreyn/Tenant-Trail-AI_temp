import '../../../backend/models/enums.dart';
import '../../../backend/models/issue_detail_data.dart';
import '../../../backend/models/issue_event.dart';
import '../utils/detail_format.dart';

enum TrailState { done, current, pending }

class TrailStep {
  final String title;
  final String subtitle;
  final TrailState state;
  final String? badge;
  final String? note;

  const TrailStep({
    required this.title,
    required this.subtitle,
    required this.state,
    this.badge,
    this.note,
  });
}

List<TrailStep> buildTrail(IssueDetailData d) {
  final steps = <TrailStep>[for (final e in d.events) _stepFor(e)];

  if (steps.isEmpty) {
    steps.add(
      TrailStep(
        title: 'Issue Reported',
        subtitle:
            'Reported by ${d.issue.reporterName ?? 'tenant'} • ${fmtDateTime(d.issue.createdAt)}',
        state: TrailState.done,
      ),
    );
  }

  final next = _nextStep(d);
  if (next != null) steps.add(next);
  return steps;
}

TrailStep _stepFor(IssueEvent e) {
  final name = e.actorName;
  final role = e.actorRole;
  final who = name == null
      ? null
      : (role == null ? name : '$name (${role.label})');
  final when = fmtDateTime(e.createdAt);

  final message = e.message;
  final showNote =
      e.type == IssueEventType.rescheduleRequested &&
      message != null &&
      message.isNotEmpty &&
      message != 'Reschedule requested';

  return TrailStep(
    title: e.type.label,
    subtitle: who == null ? when : '$who • $when',
    state: TrailState.done,
    note: showNote ? message : null,
  );
}

TrailStep? _nextStep(IssueDetailData d) {
  final s = d.schedule;
  switch (d.issue.status) {
    case IssueStatus.reported:
      return const TrailStep(
        title: 'Awaiting Acknowledgement',
        subtitle: 'Not started',
        state: TrailState.pending,
      );
    case IssueStatus.acknowledged:
      return const TrailStep(
        title: 'Scheduling',
        subtitle: 'Waiting for the landlord to propose a time',
        state: TrailState.pending,
      );
    case IssueStatus.scheduled:
      if (s == null) {
        return const TrailStep(
          title: 'Scheduling',
          subtitle: 'Waiting for the landlord to propose a time',
          state: TrailState.pending,
        );
      }
      if (s.status == ScheduleStatus.rescheduleRequested) {
        return TrailStep(
          title: 'Another time requested',
          subtitle: 'Last proposed: ${fmtRange(s.startsAt, s.endsAt)}',
          state: TrailState.current,
          note: 'Waiting for the landlord to propose a new time',
        );
      }
      return TrailStep(
        title: 'Awaiting confirmation',
        subtitle: 'Proposed: ${fmtRange(s.startsAt, s.endsAt)}',
        state: TrailState.current,
        note: 'Waiting for the tenant to confirm',
      );
    case IssueStatus.inProgress:
      return const TrailStep(
        title: 'Resolved — pending',
        subtitle: 'Not resolved yet',
        state: TrailState.pending,
      );
    case IssueStatus.resolved:
    case IssueStatus.declined:
      return null;
  }
}

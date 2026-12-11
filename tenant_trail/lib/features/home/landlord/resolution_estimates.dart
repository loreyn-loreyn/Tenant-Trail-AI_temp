import '../../../backend/models/enums.dart';
import '../../../backend/models/issue_detail_data.dart';

typedef ResolutionEstimate = ({Duration median, int count});

Map<String, ResolutionEstimate> estimateResolutionTimes(
  Iterable<IssueDetailData> completed,
) {
  final minutesByCategory = <String, List<int>>{};
  for (final detail in completed) {
    final issue = detail.issue;
    final category = issue.category.trim();
    if (issue.isDraft ||
        issue.status != IssueStatus.resolved ||
        category.isEmpty) {
      continue;
    }
    final reported = detail.events
        .where((event) => event.type == IssueEventType.reported)
        .firstOrNull;
    final resolved = detail.events
        .where((event) => event.type == IssueEventType.resolved)
        .lastOrNull;
    if (reported == null ||
        resolved == null ||
        resolved.createdAt.isBefore(reported.createdAt)) {
      continue;
    }
    final minutes = resolved.createdAt.difference(reported.createdAt).inMinutes;
    (minutesByCategory[category] ??= []).add(minutes);
  }

  final estimates = <String, ResolutionEstimate>{};
  final categories = minutesByCategory.keys.toList()..sort();
  for (final category in categories) {
    final samples = minutesByCategory[category]!..sort();
    final middle = samples.length ~/ 2;
    final median = samples.length.isOdd
        ? samples[middle]
        : ((samples[middle - 1] + samples[middle]) / 2).round();
    estimates[category] = (
      median: Duration(minutes: median),
      count: samples.length,
    );
  }
  return estimates;
}

String formatResolutionDuration(Duration duration) {
  if (duration.inHours < 1) {
    return duration.inMinutes == 0
        ? 'Under 1 min'
        : '${duration.inMinutes} min';
  }
  if (duration.inDays < 1) return '${duration.inHours} hr';
  final hours = duration.inHours.remainder(24);
  return hours == 0 ? '${duration.inDays} d' : '${duration.inDays} d $hours hr';
}

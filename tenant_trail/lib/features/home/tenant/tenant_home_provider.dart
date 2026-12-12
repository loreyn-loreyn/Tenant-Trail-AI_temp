import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/models/enums.dart';
import '../../../backend/models/issue.dart';
import '../../../backend/models/unit.dart';
import '../../../backend/providers.dart';

class TenantHomeData {
  const TenantHomeData({
    required this.tenantName,
    required this.unit,
    required this.resolvedCount,
    required this.openCount,
    required this.recentIssues,
  });

  final String tenantName;
  final Unit? unit;
  final int resolvedCount;
  final int openCount;
  final List<Issue> recentIssues;
}

final tenantHomeProvider = FutureProvider.autoDispose<TenantHomeData>((
  ref,
) async {
  final profileFuture = ref.watch(currentUserProfileProvider.future);
  final unitRepository = ref.watch(unitRepositoryProvider);
  final issueRepository = ref.watch(issueRepositoryProvider);

  final profile = await profileFuture;

  if (profile == null || profile.role != UserRole.tenant) {
    throw StateError('Tenant profile is unavailable.');
  }

  final fullName = profile.fullName.trim();
  final tenantName = fullName.isEmpty
      ? 'Tenant'
      : fullName.split(RegExp(r'\s+')).first;

  final unit = await unitRepository.getTenantActiveUnit();

  if (unit == null) {
    return TenantHomeData(
      tenantName: tenantName,
      unit: null,
      resolvedCount: 0,
      openCount: 0,
      recentIssues: const [],
    );
  }

  final issuesById = <String, Issue>{};
  const pageSize = 20;
  var page = 0;

  while (true) {
    final batch = await issueRepository.listTimelineIssues(
      page: page,
      pageSize: pageSize,
    );

    for (final issue in batch) {
      if (!issue.isDraft && issue.unitId == unit.id) {
        issuesById[issue.id] = issue;
      }
    }

    if (batch.length < pageSize) break;
    page++;
  }

  final issues = issuesById.values.toList();

  final resolvedCount = issues
      .where((issue) => issue.status == IssueStatus.resolved)
      .length;

  final openCount = issues.where((issue) {
    return issue.status == IssueStatus.reported ||
        issue.status == IssueStatus.acknowledged ||
        issue.status == IssueStatus.scheduled ||
        issue.status == IssueStatus.inProgress;
  }).length;

  issues.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  return TenantHomeData(
    tenantName: tenantName,
    unit: unit,
    resolvedCount: resolvedCount,
    openCount: openCount,
    recentIssues: issues.take(3).toList(growable: false),
  );
});

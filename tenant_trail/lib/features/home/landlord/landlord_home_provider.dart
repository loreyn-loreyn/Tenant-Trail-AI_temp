import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/models/enums.dart';
import '../../../backend/models/issue.dart';
import '../../../backend/models/unit.dart';
import '../../../backend/models/profile_models.dart';
import '../../../backend/providers.dart';

class LandlordHomeData {
  const LandlordHomeData({
    required this.landlordName,
    required this.landlordFullName,
    this.landlordAvatarUrl,
    required this.units,
    required this.openIssues,
    required this.openIssuesByUnit,
    required this.pendingRequests,
    this.managedUnitsById = const {},
    this.recentResolved = const [],
  });

  final String landlordName;
  final String landlordFullName;
  final String? landlordAvatarUrl;
  final List<Unit> units;
  final int openIssues;
  final Map<String, int> openIssuesByUnit;
  final List<Issue> pendingRequests;
  final Map<String, LandlordManagedUnit> managedUnitsById;
  final List<Issue> recentResolved;

  int get totalUnits => units.length;
}

final landlordHomeProvider = FutureProvider.autoDispose<LandlordHomeData>((
  ref,
) async {
  final profileFuture = ref.watch(currentUserProfileProvider.future);
  final unitRepository = ref.watch(unitRepositoryProvider);
  final issueRepository = ref.watch(issueRepositoryProvider);
  final profileRepository = ref.watch(profileRepositoryProvider);

  final profile = await profileFuture;

  if (profile == null || profile.role != UserRole.landlord) {
    throw StateError('Landlord profile is unavailable.');
  }

  final fullName = profile.fullName.trim();

  final landlordName = fullName.isEmpty
      ? 'Landlord'
      : fullName.split(RegExp(r'\s+')).first;

  final units = await unitRepository.listLandlordUnits();

  if (units.isEmpty) {
    return LandlordHomeData(
      landlordName: landlordName,
      landlordFullName: fullName.isEmpty ? 'Landlord' : fullName,
      landlordAvatarUrl: profile.avatarUrl,
      units: const [],
      openIssues: 0,
      openIssuesByUnit: const {},
      pendingRequests: const [],
    );
  }

  final managedUnits = await profileRepository.listLandlordManagedUnits();

  final managedUnitsById = <String, LandlordManagedUnit>{
    for (final item in managedUnits) item.unit.id: item,
  };

  final unitIds = units.map((unit) => unit.id).toSet();
  final issuesById = <String, Issue>{};

  const pageSize = 20;
  var page = 0;

  while (true) {
    final batch = await issueRepository.listTimelineIssues(
      page: page,
      pageSize: pageSize,
    );

    for (final issue in batch) {
      if (!issue.isDraft && unitIds.contains(issue.unitId)) {
        issuesById[issue.id] = issue;
      }
    }

    if (batch.length < pageSize) break;

    page++;
  }

  final issues = issuesById.values.toList();

  final openIssuesByUnit = <String, int>{for (final unit in units) unit.id: 0};

  var openIssues = 0;

  for (final issue in issues) {
    final isOpen =
        issue.status == IssueStatus.reported ||
        issue.status == IssueStatus.acknowledged ||
        issue.status == IssueStatus.scheduled ||
        issue.status == IssueStatus.inProgress;

    if (isOpen) {
      openIssues++;

      openIssuesByUnit[issue.unitId] =
          (openIssuesByUnit[issue.unitId] ?? 0) + 1;
    }
  }

  final pendingRequests = issues
      .where((issue) => issue.status == IssueStatus.reported)
      .toList();

  pendingRequests.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  final resolved = issues.where((issue) => issue.status == IssueStatus.resolved).toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  return LandlordHomeData(
    landlordName: landlordName,
    landlordFullName: fullName.isEmpty ? 'Landlord' : fullName,
    landlordAvatarUrl: profile.avatarUrl,
    units: units,
    openIssues: openIssues,
    openIssuesByUnit: openIssuesByUnit,
    pendingRequests: pendingRequests,
    managedUnitsById: managedUnitsById,
    recentResolved: resolved.take(12).toList(growable: false),
  );
});

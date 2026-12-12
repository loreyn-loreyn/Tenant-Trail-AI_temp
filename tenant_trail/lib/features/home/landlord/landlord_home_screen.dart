import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/models/enums.dart';
import '../../../backend/models/issue.dart';
import '../../../backend/models/issue_detail_data.dart';
import '../../../backend/models/profile_models.dart';
import '../../../backend/providers.dart';
import 'landlord_home_provider.dart';
import 'resolution_estimates.dart';
import 'widgets/landlord_header_section.dart';
import 'widgets/pending_requests_section.dart';
import 'widgets/my_units_section.dart';
import '../../units/add_new_unit_screen.dart';

class LandlordHomeScreen extends ConsumerStatefulWidget {
  const LandlordHomeScreen({
    super.key,
    this.onProfilePressed,
    this.onViewAllRequestsPressed,
  });

  final VoidCallback? onProfilePressed;
  final VoidCallback? onViewAllRequestsPressed;

  @override
  ConsumerState<LandlordHomeScreen> createState() => _LandlordHomeScreenState();
}

class _LandlordHomeScreenState extends ConsumerState<LandlordHomeScreen> {
  UnitFilter _selectedFilter = UnitFilter.all;
  final Set<String> _processingRequestIds = <String>{};

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(landlordHomeProvider);

    try {
      await ref.read(landlordHomeProvider.future);
    } catch (_) {}
  }

  Future<void> _showResolutionEstimates(LandlordHomeData data) async {
    final repository = ref.read(issueDetailRepositoryProvider);
    final history = Future.wait([
      for (final issue in data.recentResolved)
        () async {
          try {
            return await repository.getIssueDetail(issue.id);
          } catch (_) {
            return null;
          }
        }(),
    ]);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Repair time estimates'),
        content: FutureBuilder<List<IssueDetailData?>>(
          future: history,
          builder: (context, snapshot) {
            final details = snapshot.data;
            if (details == null) {
              return const Text('Checking recent completed reports…');
            }
            final estimates = estimateResolutionTimes(details.whereType<IssueDetailData>());
            if (estimates.isEmpty) {
              return const Text('No completed reports with both a report and a resolution timestamp are available yet.');
            }
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Median time from reporting to resolution. Each estimate needs at least three recent reports in its category.'),
                  for (final entry in estimates.entries) ...[
                    const SizedBox(height: 12),
                    Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(entry.value.count >= 3
                        ? '${formatResolutionDuration(entry.value.median)} (${entry.value.count} completed)'
                        : '${entry.value.count} completed · more history needed'),
                  ],
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddUnit(BuildContext context, WidgetRef ref) async {
    final result = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const AddNewUnitScreen()));

    if (!context.mounted) return;

    if (result == true) {
      ref.invalidate(landlordHomeProvider);
    }
  }

  String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));

    return parts
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
  }

  MaintenanceRequest _toMaintenanceRequest(Issue issue, LandlordHomeData data) {
    final unit = data.units.firstWhere((unit) => unit.id == issue.unitId);

    final reporterName = issue.reporterName?.trim();

    final tenantName = reporterName == null || reporterName.isEmpty
        ? 'Tenant'
        : reporterName;

    final nickname = unit.nickname?.trim();

    final unitAndProperty = nickname == null || nickname.isEmpty
        ? unit.unitNumber
        : '${unit.unitNumber} • $nickname';

    return MaintenanceRequest(
      id: issue.id,
      tenantName: tenantName,
      unitAndProperty: unitAndProperty,
      priority: issue.urgency.label,
      urgency: issue.urgency,
      title: issue.title,
      description: issue.description,
      avatarInitials: _getInitials(tenantName),
    );
  }

  Future<void> _showUnitFilter(BuildContext context) async {
    final selected = await showModalBottomSheet<UnitFilter>(
      context: context,
      backgroundColor: const Color(0xFFFAF9F6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Filter Units',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 12),
                _buildFilterOption(sheetContext, UnitFilter.all, 'All Units'),
                _buildFilterOption(
                  sheetContext,
                  UnitFilter.withOpenIssues,
                  'With Open Issues',
                ),
                _buildFilterOption(
                  sheetContext,
                  UnitFilter.noOpenIssues,
                  'No Open Issues',
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || selected == null) return;

    setState(() {
      _selectedFilter = selected;
    });
  }

  Widget _buildFilterOption(
    BuildContext context,
    UnitFilter filter,
    String label,
  ) {
    final isSelected = _selectedFilter == filter;

    return ListTile(
      title: Text(
        label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          color: isSelected ? const Color(0xFF236138) : const Color(0xFF1E293B),
        ),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle_rounded, color: Color(0xFF236138))
          : null,
      onTap: () => Navigator.of(context).pop(filter),
    );
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleRequestAction(
    MaintenanceRequest request,
    IssueStatus status,
  ) async {
    if (_processingRequestIds.contains(request.id)) return;

    setState(() {
      _processingRequestIds.add(request.id);
    });

    try {
      final repository = ref.read(issueDetailRepositoryProvider);

      await repository.changeStatus(request.id, status);

      if (!mounted) return;

      await _refresh(ref);

      if (!mounted) return;

      _showMessage(
        context,
        status == IssueStatus.acknowledged
            ? 'Request approved successfully.'
            : 'Request declined successfully.',
      );
    } catch (_) {
      if (!mounted) return;

      _showMessage(context, 'Unable to update the request. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _processingRequestIds.remove(request.id);
        });
      }
    }
  }

  Future<void> _showUnitDetails(
    BuildContext context,
    WidgetRef ref,
    PropertyUnit uiUnit,
  ) async {
    final managedFuture = ref
        .read(profileRepositoryProvider)
        .listLandlordManagedUnits();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFFAF9F6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: FutureBuilder<List<LandlordManagedUnit>>(
              future: managedFuture,
              builder: (context, snapshot) {
                LandlordManagedUnit? matched;
                final list = snapshot.data;
                if (list != null) {
                  for (final item in list) {
                    if (item.unit.id == uiUnit.id) {
                      matched = item;
                      break;
                    }
                  }
                }
                final tenant = matched?.activeTenant;
                final invite = matched?.pendingInvite;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F1EC),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.apartment_rounded,
                            color: Color(0xFF236138),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                uiUnit.name,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              Text(
                                uiUnit.openIssues == 0
                                    ? 'No open issues'
                                    : uiUnit.openIssues == 1
                                    ? '1 open issue'
                                    : '${uiUnit.openIssues} open issues',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: uiUnit.openIssues == 0
                                      ? const Color(0xFF236138)
                                      : const Color(0xFFC85A28),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _unitDetailRow(
                      Icons.location_on_outlined,
                      'Address',
                      uiUnit.address,
                    ),
                    const Divider(height: 22, color: Color(0xFFEAECE9)),
                    if (snapshot.connectionState == ConnectionState.waiting)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: LinearProgressIndicator(
                          color: Color(0xFF236138),
                        ),
                      )
                    else if (tenant != null)
                      _unitDetailRow(
                        Icons.person_outline_rounded,
                        'Active Tenant',
                        tenant.email.isEmpty
                            ? tenant.fullName
                            : '${tenant.fullName} (${tenant.email})',
                      )
                    else if (invite != null)
                      Row(
                        children: [
                          Expanded(
                            child: _unitDetailRow(
                              Icons.mark_email_unread_outlined,
                              invite.tenantEmail.trim().isEmpty
                                  ? 'Pending Invite'
                                  : 'Pending Invite (${invite.tenantEmail})',
                              'Code: ${invite.code}',
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: invite.code),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Invite code copied!'),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('Copy'),
                          ),
                        ],
                      )
                    else
                      _unitDetailRow(
                        Icons.person_off_outlined,
                        'Tenant',
                        'No active tenant or pending invite',
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _unitDetailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: const Color(0xFF236138)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF615E56),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E293B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final homeData = ref.watch(landlordHomeProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F5F0),
        body: Column(
          children: [
            Container(
              color: const Color(0xFF163B26),
              height: MediaQuery.paddingOf(context).top,
            ),
            Expanded(
              child: RefreshIndicator(
                color: const Color(0xFF163B26),
                onRefresh: () => _refresh(ref),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 120),
                  child: homeData.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 140),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF163B26),
                        ),
                      ),
                    ),
                    error: (error, stackTrace) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 40,
                            color: Color(0xFF163B26),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Unable to load your homepage.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () {
                              ref.invalidate(landlordHomeProvider);
                            },
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                    data: (data) => _buildHomeContent(context, ref, data),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeContent(
    BuildContext context,
    WidgetRef ref,
    LandlordHomeData data,
  ) {
    final units = data.units.map((unit) {
      final nickname = unit.nickname?.trim();
      final managedUnit = data.managedUnitsById[unit.id];

      final tenancyStatus = managedUnit == null
          ? TenancyStatus.unknown
          : managedUnit.activeTenant != null
          ? TenancyStatus.occupied
          : managedUnit.pendingInvite != null
          ? TenancyStatus.pendingInvite
          : TenancyStatus.vacant;

      return PropertyUnit(
        id: unit.id,
        name: nickname == null || nickname.isEmpty
            ? unit.unitNumber
            : '${unit.unitNumber} - $nickname',
        unitNumber: unit.unitNumber,
        nickname: nickname,
        address: unit.address,
        imagePath: 'assets/images/placeholder_residence.jpg',
        tenantCount: managedUnit == null
            ? null
            : managedUnit.activeTenant != null
            ? 1
            : 0,
        openIssues: data.openIssuesByUnit[unit.id] ?? 0,
        tenancyStatus: tenancyStatus,
      );
    }).toList();

    final filteredUnits = units.where((unit) {
      switch (_selectedFilter) {
        case UnitFilter.all:
          return true;
        case UnitFilter.withOpenIssues:
          return unit.openIssues > 0;
        case UnitFilter.noOpenIssues:
          return unit.openIssues == 0;
      }
    }).toList();

    final pendingRequests = data.pendingRequests
        .take(3)
        .map((issue) => _toMaintenanceRequest(issue, data))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LandlordHeaderSection(
          landlordName: data.landlordName,
          landlordFullName: data.landlordFullName,
          landlordAvatarUrl: data.landlordAvatarUrl,
          totalUnits: data.totalUnits,
          openIssues: data.openIssues,
          onAddUnitPressed: () => _openAddUnit(context, ref),
          onProfilePressed: widget.onProfilePressed ?? () {},
        ),
        if (data.units.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextButton.icon(
              onPressed: () => _showResolutionEstimates(data),
              icon: const Icon(Icons.schedule_outlined),
              label: const Text('Repair time estimates'),
            ),
          ),
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: PendingRequestsSection(
            requests: pendingRequests,
            processingRequestIds: _processingRequestIds,
            onViewAllPressed:
                widget.onViewAllRequestsPressed ??
                () {
                  _showMessage(context, 'Unable to open pending requests.');
                },
            onApprove: (request) =>
                _handleRequestAction(request, IssueStatus.acknowledged),
            onDecline: (request) =>
                _handleRequestAction(request, IssueStatus.declined),
          ),
        ),
        const SizedBox(height: 28),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: MyUnitsSection(
            units: filteredUnits,
            isFiltered: _selectedFilter != UnitFilter.all,
            onFilterPressed: () => _showUnitFilter(context),
            onUnitPressed: (unit) => _showUnitDetails(context, ref, unit),
          ),
        ),
      ],
    );
  }
}

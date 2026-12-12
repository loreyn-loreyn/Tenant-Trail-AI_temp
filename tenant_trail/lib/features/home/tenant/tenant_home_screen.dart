import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/tenant_trail_branding.dart';
import '../../../backend/models/issue.dart';
import '../../../backend/models/profile_models.dart';
import '../../../backend/models/unit.dart';
import '../../../backend/providers.dart';
import '../../../backend/models/enums.dart';
import '../../issue_details/open_issue_details.dart';
import 'tenant_home_provider.dart';
import 'widgets/residence_card.dart';
import 'widgets/issue_statistics.dart';

class TenantHomeScreen extends ConsumerWidget {
  const TenantHomeScreen({super.key, this.onViewAllActivityPressed});

  final VoidCallback? onViewAllActivityPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeData = ref.watch(tenantHomeProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F5F0),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF163B26), Color(0xFF1F5634)],
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: const SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 18),
                child: TenantTrailBranding(
                  logoSize: 38,
                  titleFontSize: 19,
                  showTagline: false,
                  horizontal: true,
                  lightOnDark: true,
                  logoSpacing: 10,
                ),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: const Color(0xFF163B26),
              onRefresh: () async {
                ref.invalidate(tenantHomeProvider);
                try {
                  await ref.read(tenantHomeProvider.future);
                } catch (_) {}
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 120),
                child: homeData.when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 80),
                      child: CircularProgressIndicator(
                        color: Color(0xFF163B26),
                      ),
                    ),
                  ),
                  error: (error, stackTrace) => Center(
                    child: Column(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 40,
                          color: Color(0xFFB84A27),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Unable to load your homepage.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () {
                            ref.invalidate(tenantHomeProvider);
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
    );
  }

  Future<void> _showResidenceDetails(
    BuildContext context,
    WidgetRef ref,
    TenantHomeData data,
    Unit unit,
  ) async {
    final detailsFuture = ref
        .read(profileRepositoryProvider)
        .getTenantUnitDetails();

    final nickname = unit.nickname?.trim() ?? '';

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
            child: FutureBuilder<TenantUnitDetails?>(
              future: detailsFuture,
              builder: (context, snapshot) {
                final landlord = snapshot.data?.landlord;

                final landlordName =
                    (landlord?.fullName.trim().isNotEmpty ?? false)
                    ? landlord!.fullName.trim()
                    : 'Landlord';

                final landlordEmail = landlord?.email.trim() ?? '';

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
                            color: const Color(0xFF236138)
                                .withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.home_rounded,
                            color: Color(0xFF236138),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nickname.isEmpty
                                    ? unit.unitNumber
                                    : '${unit.unitNumber} - $nickname',
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              const Text(
                                'Active Tenancy',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF236138),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _detailRow(
                      Icons.location_on_outlined,
                      'Address',
                      unit.address,
                    ),
                    const Divider(height: 22, color: Color(0xFFEAECE9)),
                    _detailRow(
                      Icons.assignment_outlined,
                      'Issues',
                      '${data.openCount} open • '
                          '${data.resolvedCount} resolved',
                    ),
                    const Divider(height: 22, color: Color(0xFFEAECE9)),
                    if (snapshot.connectionState == ConnectionState.waiting)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: LinearProgressIndicator(
                          color: Color(0xFF236138),
                        ),
                      )
                    else
                      _detailRow(
                        Icons.person_outline_rounded,
                        'Landlord',
                        landlordEmail.isEmpty
                            ? landlordName
                            : '$landlordName ($landlordEmail)',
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

  Widget _detailRow(IconData icon, String label, String value) {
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
                  fontFamily: 'Manrope',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF615E56),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontFamily: 'Manrope',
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

  Widget _buildHomeContent(
    BuildContext context,
    WidgetRef ref,
    TenantHomeData data,
  ) {
    final unit = data.unit;
    final nickname = unit?.nickname?.trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Welcome back',
          style: TextStyle(
            fontFamily: 'Manrope',
            fontWeight: FontWeight.w600,
            fontSize: 18,
            letterSpacing: 0.2,
            color: Color(0xFF615E56),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Hello, ${data.tenantName}',
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontWeight: FontWeight.w800,
            fontSize: 32,
            height: 1.2,
            color: Color(0xFF236138),
          ),
        ),
        const SizedBox(height: 24),

        if (unit != null)
          ResidenceCard(
            unitName: unit.unitNumber,
            propertyName: nickname,
            address: unit.address,
            onTap: () => _showResidenceDetails(context, ref, data, unit),
          )
        else
          _buildEmptyCard(
            icon: Icons.home_outlined,
            message: 'You are not currently assigned to a unit.',
          ),

        const SizedBox(height: 20),

        IssueStatistics(
          resolvedCount: data.resolvedCount,
          openCount: data.openCount,
        ),

        const SizedBox(height: 28),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Recent Activity',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  color: Color(0xFF236138),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onViewAllActivityPressed,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF236138),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'View All',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        if (data.recentIssues.isEmpty)
          _buildEmptyCard(
            icon: Icons.history_rounded,
            message: 'No recent activity yet.',
          )
        else
          ...List.generate(
            data.recentIssues.length,
            (index) => _buildActivityCard(
              context,
              ref,
              data.recentIssues[index],
              isFirst: index == 0,
              isLast: index == data.recentIssues.length - 1,
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyCard({required IconData icon, required String message}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: const Color(0xFF236138)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: 13,
              color: Color(0xFF615E56),
            ),
          ),
        ],
      ),
    );
  }

  String _formatActivityDate(DateTime timestamp) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final date = timestamp.toLocal();
    final now = DateTime.now();

    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    final timeLabel = '$hour:$minute $period';

    if (isToday) {
      return 'Today, $timeLabel';
    }

    final month = months[date.month - 1];

    if (date.year == now.year) {
      return '$month ${date.day}, $timeLabel';
    }

    return '$month ${date.day}, ${date.year}, $timeLabel';
  }

  Widget _buildActivityCard(
    BuildContext context,
    WidgetRef ref,
    Issue issue, {
    required bool isFirst,
    required bool isLast,
  }) {
    const brandGreen = Color(0xFF236138);
    const issueOrange = Color(0xFFC85A28);

    final dateLabel = _formatActivityDate(issue.updatedAt);

    final Color statusColor;

    switch (issue.status) {
      case IssueStatus.reported:
        statusColor = issueOrange;
        break;

      case IssueStatus.acknowledged:
      case IssueStatus.scheduled:
      case IssueStatus.inProgress:
        statusColor = const Color(0xFF427EAF);
        break;

      case IssueStatus.resolved:
        statusColor = brandGreen;
        break;

      case IssueStatus.declined:
        statusColor = const Color(0xFFB94A48);
        break;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                if (!isFirst)
                  Positioned(
                    top: 0,
                    height: 14,
                    child: Container(
                      width: 2,
                      color: brandGreen.withValues(alpha: 0.22),
                    ),
                  ),

                if (!isLast)
                  Positioned(
                    top: 14,
                    bottom: 0,
                    child: Container(
                      width: 2,
                      color: brandGreen.withValues(alpha: 0.22),
                    ),
                  ),

                Positioned(
                  top: 6,
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: issue.status == IssueStatus.reported
                          ? const Color(0xFFFDF9F5)
                          : statusColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: statusColor, width: 2),
                    ),
                    child: issue.status == IssueStatus.resolved
                        ? const Icon(
                            Icons.check_rounded,
                            size: 10,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Material(
                color: Colors.white.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    await openIssueDetails(
                      context: context,
                      issueId: issue.id,
                      role: UserRole.tenant,
                    );

                    if (!context.mounted) return;

                    ref.invalidate(tenantHomeProvider);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: statusColor, width: 3),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(11, 14, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                issue.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                            ),

                            const SizedBox(width: 8),

                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                issue.status.label,
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),

                        if (issue.description.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            issue.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12,
                              height: 1.4,
                              color: Color(0xFF615E56),
                            ),
                          ),
                        ],

                        const SizedBox(height: 10),

                        Text(
                          dateLabel,
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11,
                            color: Color(0xFF615E56),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

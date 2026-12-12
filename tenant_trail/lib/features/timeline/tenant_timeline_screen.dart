import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/models/enums.dart';
import '../../backend/models/issue.dart';
import '../../core/theme/timeline_colors.dart';
import 'models/timeline_role.dart';
import 'state/timeline_controller.dart';
import 'widgets/timeline_list.dart';

class TenantTimelineScreen extends ConsumerStatefulWidget {
  const TenantTimelineScreen({super.key, this.onIssueTap});

  final ValueChanged<Issue>? onIssueTap;

  @override
  ConsumerState<TenantTimelineScreen> createState() =>
      _TenantTimelineScreenState();
}

class _TenantTimelineScreenState extends ConsumerState<TenantTimelineScreen> {
  static const _filters = <IssueStatus?>[
    null,
    IssueStatus.reported,
    IssueStatus.acknowledged,
    IssueStatus.scheduled,
    IssueStatus.inProgress,
    IssueStatus.resolved,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(timelineControllerProvider.notifier).start();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(timelineControllerProvider);
    final controller = ref.read(timelineControllerProvider.notifier);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: TimelineColors.primaryDark,
        body: Column(
          children: [
            const SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 18),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Activity Timeline',
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: TimelineColors.background,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 62,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                          itemCount: _filters.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, index) {
                            final status = _filters[index];
                            final selected = state.status == status;
                            return GestureDetector(
                              onTap: () => controller.setStatus(status),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? TimelineColors.primaryDark
                                      : TimelineColors.card,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: selected
                                        ? TimelineColors.primaryDark
                                        : TimelineColors.line,
                                  ),
                                ),
                                child: Text(
                                  status == null ? 'All' : status.label,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: selected
                                        ? Colors.white
                                        : TimelineColors.secondary,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: TimelineList(
                          issues: state.issues,
                          role: TimelineRole.tenant,
                          isLoading: state.isLoading,
                          isLoadingMore: state.isLoadingMore,
                          hasMore: state.hasMore,
                          errorMessage: state.errorMessage,
                          onRetry: controller.refresh,
                          onRefresh: controller.refresh,
                          onLoadMore: controller.loadMore,
                          onIssueTap: widget.onIssueTap,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

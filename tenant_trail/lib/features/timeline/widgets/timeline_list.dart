import 'package:material_ui/material_ui.dart';

import '../../../backend/models/issue.dart';
import '../../../core/theme/timeline_colors.dart';
import '../models/timeline_role.dart';
import 'timeline_item.dart';

class TimelineList extends StatelessWidget {
  const TimelineList({
    super.key,
    required this.issues,
    required this.role,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.errorMessage,
    this.onRetry,
    this.onRefresh,
    this.onLoadMore,
    this.onIssueTap,
  });

  final List<Issue> issues;
  final TimelineRole role;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onLoadMore;
  final ValueChanged<Issue>? onIssueTap;

  @override
  Widget build(BuildContext context) {
    if (isLoading && issues.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (errorMessage != null && issues.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: TimelineColors.tertiary,
              ),
              const SizedBox(height: 12),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: TimelineColors.tertiary),
              ),
              const SizedBox(height: 12),
              TextButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }

    if (issues.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 48,
              color: TimelineColors.tertiary,
            ),
            SizedBox(height: 12),
            Text(
              'No issues found',
              style: TextStyle(color: TimelineColors.tertiary),
            ),
          ],
        ),
      );
    }

    final showFooter = isLoadingMore || errorMessage != null;

    final list = NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (errorMessage == null && n.metrics.extentAfter < 300) {
          onLoadMore?.call();
        }
        return false;
      },
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
        itemCount: issues.length + (showFooter ? 1 : 0),
        itemBuilder: (_, i) {
          if (i >= issues.length) return _footer();
          return TimelineItem(
            issue: issues[i],
            role: role,
            isLast: !hasMore && i == issues.length - 1,
            onTap: onIssueTap == null ? null : () => onIssueTap!(issues[i]),
          );
        },
      ),
    );

    if (onRefresh == null) return list;
    return RefreshIndicator(onRefresh: onRefresh!, child: list);
  }

  Widget _footer() {
    if (isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    return Center(
      child: TextButton(
        onPressed: onLoadMore,
        child: const Text("Couldn't load more. Tap to retry"),
      ),
    );
  }
}

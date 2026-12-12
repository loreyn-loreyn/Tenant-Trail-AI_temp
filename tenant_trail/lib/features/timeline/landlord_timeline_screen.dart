import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/models/enums.dart';
import '../../backend/models/issue.dart';
import '../../core/theme/timeline_colors.dart';
import 'models/timeline_role.dart';
import 'state/timeline_controller.dart';
import 'widgets/timeline_list.dart';

class LandlordTimelineScreen extends ConsumerStatefulWidget {
  const LandlordTimelineScreen({super.key, this.onIssueTap});

  final ValueChanged<Issue>? onIssueTap;

  @override
  ConsumerState<LandlordTimelineScreen> createState() =>
      _LandlordTimelineScreenState();
}

class _LandlordTimelineScreenState
    extends ConsumerState<LandlordTimelineScreen> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;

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
    _searchFocus.addListener(() {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(timelineControllerProvider.notifier).start();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        ref.read(timelineControllerProvider.notifier).setQuery(value);
      }
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _searchFocus.unfocus();
    setState(() {});
    _debounce?.cancel();
    ref.read(timelineControllerProvider.notifier).setQuery('');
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
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Activity Timeline',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      onChanged: _onQueryChanged,
                      onTapOutside: (_) => _searchFocus.unfocus(),
                      style: const TextStyle(
                        fontSize: 15.5,
                        color: TimelineColors.neutral,
                      ),
                      decoration: InputDecoration(
                        hintText: _searchFocus.hasFocus
                            ? null
                            : 'Search issues',
                        hintStyle: const TextStyle(
                          fontSize: 15.5,
                          color: TimelineColors.tertiary,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 22,
                          color: TimelineColors.secondary,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 20,
                                  color: TimelineColors.secondary,
                                ),
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 13,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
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
                          role: TimelineRole.landlord,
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

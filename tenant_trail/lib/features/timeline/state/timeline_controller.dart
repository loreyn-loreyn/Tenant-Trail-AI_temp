import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/models/enums.dart';
import '../../../backend/models/issue.dart';
import '../../../backend/providers.dart';
import '../../../backend/repositories/issue_repository.dart';

const timelinePageSize = 20;

class TimelineState {
  const TimelineState({
    this.issues = const [],
    this.status,
    this.query = '',
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.errorMessage,
  });

  final List<Issue> issues;
  final IssueStatus? status;
  final String query;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;

  TimelineState copyWith({
    List<Issue>? issues,
    IssueStatus? status,
    bool clearStatus = false,
    String? query,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? errorMessage,
    bool clearError = false,
  }) => TimelineState(
    issues: issues ?? this.issues,
    status: clearStatus ? null : (status ?? this.status),
    query: query ?? this.query,
    isLoading: isLoading ?? this.isLoading,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    hasMore: hasMore ?? this.hasMore,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
  );
}

final timelineControllerProvider =
    NotifierProvider<TimelineController, TimelineState>(TimelineController.new);

class TimelineController extends Notifier<TimelineState> {
  int _page = 0;
  int _requestId = 0;

  @override
  TimelineState build() {
    ref.watch(authStateProvider);
    _page = 0;
    _requestId++;
    return const TimelineState();
  }

  Future<void> start() {
    state = const TimelineState(isLoading: true);
    return _load(reset: true);
  }

  Future<void> refresh() => _load(reset: true);

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    await _load(reset: false);
  }

  Future<void> setStatus(IssueStatus? status) {
    state = state.copyWith(status: status, clearStatus: status == null);
    return _load(reset: true);
  }

  Future<void> setQuery(String query) {
    final trimmed = query.trim();
    if (trimmed == state.query) return Future.value();
    state = state.copyWith(query: trimmed);
    return _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    final requestId = ++_requestId;
    final page = reset ? 0 : _page + 1;
    state = state.copyWith(
      isLoading: reset,
      isLoadingMore: !reset,
      clearError: true,
    );

    try {
      final items = await ref
          .read(issueRepositoryProvider)
          .listTimelineIssues(
            status: state.status,
            searchQuery: state.query,
            page: page,
            pageSize: timelinePageSize,
          );
      if (requestId != _requestId) return;
      _page = page;
      state = state.copyWith(
        issues: reset ? items : [...state.issues, ...items],
        isLoading: false,
        isLoadingMore: false,
        hasMore: items.length == timelinePageSize,
      );
    } on IssueRepositoryException catch (error) {
      if (requestId != _requestId) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: error.message,
      );
    } catch (_) {
      if (requestId != _requestId) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: 'Something went wrong. Please try again.',
      );
    }
  }
}

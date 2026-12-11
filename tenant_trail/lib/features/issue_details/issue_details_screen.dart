import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/models/enums.dart';
import '../../backend/models/issue_detail_data.dart';
import '../../backend/models/issue_note.dart';
import '../../backend/models/issue_schedule.dart';
import '../../backend/providers.dart';
import '../../backend/repositories/issue_detail_repository.dart';
import '../../backend/repositories/issue_repository.dart';
import '../../core/theme/issue_details_colors.dart';
import '../home/landlord/landlord_home_provider.dart';
import '../home/tenant/tenant_home_provider.dart';
import 'models/trail_step.dart';
import 'utils/detail_format.dart';
import 'utils/repair_summary.dart';
import 'widgets/notes_tab.dart';
import 'widgets/photos_tab.dart';
import 'widgets/schedule_card.dart';
import 'widgets/status_pill.dart';
import 'widgets/status_trail.dart';

/// Issue Details for both roles. Loads everything with
/// IssueDetailRepository.getIssueDetail and sends every action back through
/// the repository, which enforces who may do what.
/// - status == reported  -> short layout (photo, info, short trail)
/// - any later status    -> tabbed layout (History / Photos / Notes)
class IssueDetailsScreen extends ConsumerStatefulWidget {
  const IssueDetailsScreen({
    super.key,
    required this.issueId,
    required this.role,
  });

  final String issueId;
  final UserRole role;

  @override
  ConsumerState<IssueDetailsScreen> createState() => _IssueDetailsScreenState();
}

class _Action {
  const _Action(this.label, this.icon, this.onTap, {this.primary = true});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;
}

class _IssueDetailsScreenState extends ConsumerState<IssueDetailsScreen> {
  static const _label = TextStyle(
    fontSize: 10,
    letterSpacing: 0.6,
    fontWeight: FontWeight.w600,
    color: DetailColors.tertiary,
  );
  static const _tabLabels = ['History', 'Photos', 'Notes'];

  IssueDetailData? _data;
  String? _error;
  bool _busy = false;
  int _tab = 0;
  StreamSubscription<List<IssueNote>>? _notesSub;

  bool get _isLandlord => widget.role == UserRole.landlord;
  IssueDetailRepository get _repo => ref.read(issueDetailRepositoryProvider);
  String? get _userId => ref.read(authRepositoryProvider).currentUserId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notesSub?.cancel();
    super.dispose();
  }

  // ---- Loading ----

  /// [silent] reloads in the background (after an action or pull to refresh)
  /// and reports problems with a message instead of replacing the screen.
  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _error = null);
    try {
      final data = await _repo.getIssueDetail(widget.issueId);
      if (!mounted) return;
      setState(() => _data = data);
      _watchNotes();
    } on IssueRepositoryException catch (error) {
      if (!mounted) return;
      if (silent) {
        _toast(error.message);
      } else {
        setState(() => _error = error.message);
      }
    } catch (_) {
      if (!mounted) return;
      const message = 'Something went wrong. Please try again.';
      if (silent) {
        _toast(message);
      } else {
        setState(() => _error = message);
      }
    }
  }

  /// New notes (including the other person's) appear without a refresh.
  void _watchNotes() {
    _notesSub ??= _repo.watchNotes(widget.issueId).listen((notes) {
      final data = _data;
      if (!mounted || data == null) return;
      setState(() => _data = data.copyWith(notes: notes));
    }, onError: (_) {});
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ---- Actions ----

  /// Runs one repository action, then reloads. Returns true if it worked.
  /// The repository decides who may do what, so errors such as "Only the
  /// landlord can do this" are shown as they come.
  Future<bool> _run(
    Future<void> Function() action, {
    bool refreshHome = false,
  }) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return false;
      if (refreshHome) {
        ref.invalidate(currentUserProfileProvider);
        ref.invalidate(landlordHomeProvider);
        ref.invalidate(tenantHomeProvider);
      }
      await _load(silent: true);
      return true;
    } on IssueRepositoryException catch (error) {
      if (mounted) _toast(error.message);
      return false;
    } catch (_) {
      if (mounted) _toast('Something went wrong. Please try again.');
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _acknowledge() => _run(
        () => _repo.changeStatus(widget.issueId, IssueStatus.acknowledged),
        refreshHome: true,
      );

  Future<void> _decline() async {
    final ok = await _confirm(
      title: 'Decline this issue?',
      body: 'The tenant will see it as declined.',
      confirmLabel: 'Decline',
    );
    if (!ok) return;
    await _run(
      () => _repo.changeStatus(widget.issueId, IssueStatus.declined),
      refreshHome: true,
    );
  }

  Future<void> _resolve() => _run(
        () => _repo.changeStatus(widget.issueId, IssueStatus.resolved),
        refreshHome: true,
      );

  Future<void> _proposeTime() async {
    final range = await _pickSchedule();
    if (range == null) return;
    await _run(
      () => _repo.proposeSchedule(
        issueId: widget.issueId,
        startsAt: range.start,
        endsAt: range.end,
      ),
      refreshHome: true,
    );
  }

  Future<void> _confirmSchedule() => _run(
        () => _repo.confirmSchedule(widget.issueId),
        refreshHome: true,
      );

  Future<void> _requestReschedule() async {
    final message = await showDialog<String>(
      context: context,
      builder: (_) => const _MessageDialog(),
    );
    if (message == null) return; // cancelled
    await _run(
      () => _repo.requestReschedule(
        widget.issueId,
        message: message.isEmpty ? null : message,
      ),
      refreshHome: true,
    );
  }

  Future<bool> _addNote(String body) => _run(
        () => _repo.addNote(issueId: widget.issueId, body: body),
      );

  void _addPhoto() {
    // TODO: needs the image_picker package (ask the team before editing pubspec).
    // Then upload with IssueRepository.uploadPhoto and reload.
    _toast('Photo picker not connected yet');
  }

  // ---- Pickers and dialogs ----

  Future<({DateTime start, DateTime end})?> _pickSchedule() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      helpText: 'Pick a day',
    );
    if (date == null || !mounted) return null;

    final startTime = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: 'Start time',
    );
    if (startTime == null || !mounted) return null;

    final endTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: (startTime.hour + 2) % 24,
        minute: startTime.minute,
      ),
      helpText: 'End time',
    );
    if (endTime == null) return null;

    final start = DateTime(
      date.year, date.month, date.day, startTime.hour, startTime.minute,
    );
    final end = DateTime(
      date.year, date.month, date.day, endTime.hour, endTime.minute,
    );
    if (!end.isAfter(start)) {
      _toast('The end time must be after the start time.');
      return null;
    }
    return (start: start, end: end);
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  // ---- What the user can do (by role and status) ----

  List<_Action> _actions(IssueDetailData d) {
    if (!_isLandlord) return const [];
    switch (d.issue.status) {
      case IssueStatus.reported:
        return [
          _Action('Decline', Icons.close, _decline, primary: false),
          _Action('Acknowledge', Icons.assignment_turned_in_outlined,
              _acknowledge),
        ];
      case IssueStatus.acknowledged:
        return [
          _Action('Propose time', Icons.event_outlined, _proposeTime),
        ];
      case IssueStatus.scheduled:
        final asked =
            d.schedule?.status == ScheduleStatus.rescheduleRequested;
        return [
          _Action(
            asked ? 'Propose new time' : 'Change proposed time',
            Icons.event_repeat_outlined,
            _proposeTime,
          ),
        ];
      case IssueStatus.inProgress:
        return [
          _Action('Mark as Resolved', Icons.check_circle_outline, _resolve),
        ];
      case IssueStatus.resolved:
      case IssueStatus.declined:
        return const [];
    }
  }

  /// The person who did not propose the time may confirm it or ask for another.
  bool _canRespond(IssueDetailData d, IssueSchedule s) =>
      d.issue.status == IssueStatus.scheduled &&
      s.awaitingResponse &&
      s.proposedBy != _userId;

  String _scheduleStatusText(IssueSchedule s) {
    final mine = s.proposedBy == _userId;
    final other = _isLandlord ? 'tenant' : 'landlord';
    switch (s.status) {
      case ScheduleStatus.proposed:
        return mine
            ? 'Proposed by you. Waiting for the $other to confirm.'
            : 'Proposed by the $other';
      case ScheduleStatus.confirmed:
        return 'Confirmed';
      case ScheduleStatus.rescheduleRequested:
        return mine
            ? 'The $other asked for another time.'
            : 'You asked for another time. Waiting for the $other.';
    }
  }

  // ---- UI ----

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final actions = data == null ? const <_Action>[] : _actions(data);

    return Scaffold(
      backgroundColor: DetailColors.background,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFDDE7DD),
              Color(0xFFF4F1EA),
              Color(0xFFF8E8DF),
            ],
            stops: [0.0, 0.3, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _appBar(),
              if (_busy) const LinearProgressIndicator(minHeight: 2),
              Expanded(child: _body(data)),
              if (actions.isNotEmpty) _actionBar(actions),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(IssueDetailData? data) {
    if (data == null) {
      if (_error != null) return _errorView();
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: data.issue.status == IssueStatus.reported
          ? _reportedBody(data)
          : _tabbedBody(data),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline,
                size: 48, color: DetailColors.tertiary),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: DetailColors.tertiary),
            ),
            const SizedBox(height: 12),
            TextButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }

  Widget _appBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back, color: DetailColors.primaryDark),
          ),
          const Expanded(
            child: Text(
              'Issue Details',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: DetailColors.primaryDark,
              ),
            ),
          ),
          if (_data case final detail?)
            TextButton(
              onPressed: () => _showRepairSummary(detail),
              child: const Text('Summary'),
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }

  Future<void> _showRepairSummary(IssueDetailData detail) async {
    final latestEvent = detail.events.lastOrNull;
    final note = selectRepairSummaryNote(detail);
    final schedule = detail.schedule;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Repair summary'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Status: ${detail.issue.status.label}'),
              if (latestEvent != null) ...[
                const SizedBox(height: 12),
                Text('Latest history event: ${latestEvent.type.label}'),
                Text(fmtDateTime(latestEvent.createdAt)),
              ],
              if (schedule != null &&
                  detail.issue.status != IssueStatus.resolved &&
                  detail.issue.status != IssueStatus.declined) ...[
                const SizedBox(height: 12),
                Text('Schedule: ${schedule.status.label}'),
                if (schedule.status != ScheduleStatus.rescheduleRequested)
                  Text(fmtRange(schedule.startsAt, schedule.endsAt)),
              ],
              if (note != null) ...[
                const SizedBox(height: 12),
                Text('Note from ${fmtDateYear(note.createdAt)}'),
                Text('“${note.body.trim()}”', maxLines: 5, overflow: TextOverflow.ellipsis),
              ],
            ],
          ),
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

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DetailColors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _urgency(Urgency u) {
    final high = u == Urgency.high;
    final color = u.detailColor;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          high ? Icons.warning_amber_rounded : Icons.circle,
          size: high ? 14 : 8,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          u.label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

  // Layout 1: status == reported
  Widget _reportedBody(IssueDetailData d) {
    final issue = d.issue;
    final firstPhoto = d.photos.isEmpty ? '' : (d.photos.first.signedUrl ?? '');
    final unit = issue.unitNumber;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            aspectRatio: 1.35,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PhotoBox(firstPhoto),
                Positioned(
                  top: 12,
                  left: 12,
                  child: StatusPill(issue.status, onPhoto: true),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                issue.title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: DetailColors.neutral,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Reported on ${fmtDateYear(issue.createdAt)}'
                '${unit == null || unit.isEmpty ? '' : ' • $unit'}',
                style: const TextStyle(
                  fontSize: 12,
                  color: DetailColors.tertiary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                issue.description,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: DetailColors.neutral,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('DATE LOGGED', style: _label),
                  const SizedBox(height: 4),
                  Text(
                    fmtDateYear(issue.createdAt),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('URGENCY', style: _label),
                  const SizedBox(height: 4),
                  _urgency(issue.urgency),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('STATUS TRAIL', style: _label),
              const SizedBox(height: 14),
              StatusTrail(steps: buildTrail(d)),
            ],
          ),
        ),
      ],
    );
  }

  // Layout 2: every later status
  Widget _tabbedBody(IssueDetailData d) {
    final issue = d.issue;
    final schedule = d.schedule;
    final ticket = issue.ticketNo.isEmpty ? '' : 'Ticket #${issue.ticketNo} • ';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                issue.title,
                style: const TextStyle(
                  fontSize: 24,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  color: DetailColors.primaryDark,
                ),
              ),
            ),
            const SizedBox(width: 8),
            StatusPill(issue.status),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${ticket}Reported ${fmtAgo(issue.createdAt)}',
          style: const TextStyle(fontSize: 12, color: DetailColors.tertiary),
        ),
        const SizedBox(height: 16),
        _tabs(),
        const SizedBox(height: 12),
        _card(child: _tabContent(d)),
        const SizedBox(height: 12),
        if (schedule != null && issue.status != IssueStatus.declined)
          ScheduleCard(
            schedule: schedule,
            statusText: _scheduleStatusText(schedule),
            canRespond: _canRespond(d, schedule),
            busy: _busy,
            onConfirm: _confirmSchedule,
            onReschedule: _requestReschedule,
          ),
        const SizedBox(height: 16),
        _footer(d),
      ],
    );
  }

  Widget _tabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE9E5DC),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _tabLabels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _tab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _tab == i
                        ? DetailColors.primaryDark
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _tabLabels[i],
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _tab == i ? Colors.white : DetailColors.neutral,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tabContent(IssueDetailData d) {
    switch (_tab) {
      case 1:
        return PhotosTab(
          photoUrls: [for (final p in d.photos) p.signedUrl ?? ''],
          onAddPhoto: _addPhoto,
        );
      case 2:
        return NotesTab(notes: d.notes, onAdd: _addNote);
      default:
        return StatusTrail(steps: buildTrail(d));
    }
  }

  Widget _footer(IssueDetailData d) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Icon(Icons.calendar_today_outlined,
                size: 14, color: DetailColors.tertiary),
            const SizedBox(width: 6),
            const Text(
              'Date Logged: ',
              style: TextStyle(fontSize: 12, color: DetailColors.tertiary),
            ),
            Text(
              fmtDate(d.issue.createdAt),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: DetailColors.neutral,
              ),
            ),
          ],
        ),
        Row(
          children: [
            const Text(
              'Urgency: ',
              style: TextStyle(fontSize: 12, color: DetailColors.tertiary),
            ),
            _urgency(d.issue.urgency),
          ],
        ),
      ],
    );
  }

  Widget _actionBar(List<_Action> actions) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        children: [
          for (var i = 0; i < actions.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
                child: _actionButton(actions[i]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actionButton(_Action action) {
    final onPressed = _busy ? null : action.onTap;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    const text = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);

    return SizedBox(
      height: 52,
      child: action.primary
          ? FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(action.icon),
              label: Text(action.label),
              style: FilledButton.styleFrom(
                backgroundColor: DetailColors.primaryDark,
                shape: shape,
                textStyle: text,
              ),
            )
          : OutlinedButton.icon(
              onPressed: onPressed,
              icon: Icon(action.icon),
              label: Text(action.label),
              style: OutlinedButton.styleFrom(
                foregroundColor: DetailColors.neutral,
                side: const BorderSide(color: DetailColors.line),
                shape: shape,
                textStyle: text,
              ),
            ),
    );
  }
}

/// Asks for an optional message when the tenant requests another time.
/// Pops with the text (maybe empty), or null when cancelled.
class _MessageDialog extends StatefulWidget {
  const _MessageDialog();

  @override
  State<_MessageDialog> createState() => _MessageDialogState();
}

class _MessageDialogState extends State<_MessageDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Request another time'),
      content: TextField(
        controller: _controller,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'Optional message, e.g. "I am free after 2 PM"',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Send'),
        ),
      ],
    );
  }
}

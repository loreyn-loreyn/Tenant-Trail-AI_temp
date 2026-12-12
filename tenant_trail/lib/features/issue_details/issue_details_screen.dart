import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/models/enums.dart';
import '../../backend/models/issue_detail_data.dart';
import '../../backend/models/issue_note.dart';
import '../../backend/models/issue_photo.dart';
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
import 'utils/issue_pdf_exporter.dart';
import 'widgets/notes_tab.dart';
import 'widgets/photos_tab.dart';
import 'widgets/schedule_card.dart';
import 'widgets/status_trail.dart';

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
  static const _heroDark = Color(0xFF163B26);
  static const _heroMid = Color(0xFF23593A);
  static const _tabLabels = ['History', 'Photos', 'Notes'];

  IssueDetailData? _data;
  String? _error;
  bool _busy = false;
  int _tab = 0;
  int _prevTab = 0;
  StreamSubscription<List<IssueNote>>? _notesSub;

  bool get _isLandlord => widget.role == UserRole.landlord;
  IssueDetailRepository get _repo => ref.read(issueDetailRepositoryProvider);
  IssueRepository get _issueRepo => ref.read(issueRepositoryProvider);
  String? get _userId => ref.read(authRepositoryProvider).currentUserId;
  final _picker = ImagePicker();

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

  // Photo Resolution (supports both Mock bytes & Supabase signed URLs)

  List<PhotoSource> _resolvePhotos(List<IssuePhoto> photos) {
    final mockStore = ref.read(mockStoreProvider);
    final resolved = <PhotoSource>[];
    for (final p in photos) {
      final bytes = mockStore.photoBytes[p.storagePath];
      final url = p.signedUrl ?? '';
      final source = PhotoSource(url: url, bytes: bytes);
      if (source.hasImage) resolved.add(source);
    }
    return resolved;
  }

  // Loading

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

  void _watchNotes() {
    _notesSub ??= _repo.watchNotes(widget.issueId).listen((notes) {
      final data = _data;
      if (!mounted || data == null) return;
      setState(() => _data = data.copyWith(notes: notes));
    }, onError: (_) {});
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontSize: 14.5)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: DetailColors.neutral,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // Actions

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

  Future<void> _confirmSchedule() =>
      _run(() => _repo.confirmSchedule(widget.issueId), refreshHome: true);

  Future<void> _requestReschedule() async {
    final message = await showDialog<String>(
      context: context,
      builder: (_) => const _MessageDialog(),
    );
    if (message == null) return;
    await _run(
      () => _repo.requestReschedule(
        widget.issueId,
        message: message.isEmpty ? null : message,
      ),
      refreshHome: true,
    );
  }

  Future<bool> _addNote(String body) =>
      _run(() => _repo.addNote(issueId: widget.issueId, body: body));

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: DetailColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: DetailColors.line,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Add a photo',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: DetailColors.neutral,
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: DetailColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    color: DetailColors.primary,
                  ),
                ),
                title: const Text(
                  'Take a photo',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: DetailColors.neutral,
                  ),
                ),
                subtitle: const Text(
                  'Use your camera to capture the issue',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: DetailColors.secondary,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              const Divider(height: 12, color: DetailColors.line),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: DetailColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.photo_library_outlined,
                    color: DetailColors.neutral,
                  ),
                ),
                title: const Text(
                  'Upload from gallery',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: DetailColors.neutral,
                  ),
                ),
                subtitle: const Text(
                  'Choose an existing photo from your device',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: DetailColors.secondary,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;
    await _pickAndUploadPhoto(source);
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final lower = picked.name.toLowerCase();
      final contentType = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
      final ok = await _run(
        () => _issueRepo.uploadPhoto(
          issueId: widget.issueId,
          bytes: bytes,
          contentType: contentType,
        ),
        refreshHome: true,
      );
      if (ok && mounted) _toast('Photo added');
    } on PlatformException {
      if (mounted) _toast('Could not access photos. Check app permissions.');
    } catch (_) {
      if (mounted) _toast('Could not upload photo. Please try again.');
    }
  }

  Future<void> _exportRecord(IssueDetailData d) async {
    try {
      setState(() => _busy = true);
      await exportIssuePdf(
        d,
        title: _cleanTitle(d.issue.title),
        category: _categoryName(d.issue.title),
      );
    } catch (e, st) {
      debugPrint('PDF export failed: $e\n$st');
      if (mounted) _toast('Could not generate PDF. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Custom-Themed Pickers & Dialogs

  ThemeData _pickerTheme(BuildContext context) {
    final base = Theme.of(context);
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: DetailColors.primary,
        onPrimary: Colors.white,
        surface: DetailColors.card,
        onSurface: DetailColors.neutral,
        primaryContainer: DetailColors.primarySoft,
        onPrimaryContainer: DetailColors.primaryDark,
        secondaryContainer: DetailColors.primarySoft,
        onSecondaryContainer: DetailColors.primaryDark,
        tertiaryContainer: DetailColors.primarySoft,
        onTertiaryContainer: DetailColors.primaryDark,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: DetailColors.card,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: DetailColors.background,
        headerForegroundColor: DetailColors.neutral,
        dividerColor: DetailColors.line,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: DetailColors.card,
        hourMinuteColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? DetailColors.primarySoft
              : DetailColors.surfaceVariant,
        ),
        hourMinuteTextColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? DetailColors.primaryDark
              : DetailColors.neutral,
        ),
        dayPeriodColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? DetailColors.primary
              : DetailColors.surfaceVariant,
        ),
        dayPeriodTextColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : DetailColors.neutral,
        ),
        dayPeriodBorderSide: const BorderSide(color: DetailColors.line),
        dialBackgroundColor: DetailColors.background,
        dialHandColor: DetailColors.primary,
        dialTextColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : DetailColors.neutral,
        ),
        entryModeIconColor: DetailColors.secondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: DetailColors.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Future<({DateTime start, DateTime end})?> _pickSchedule() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      helpText: 'Pick a day',
      builder: (context, child) =>
          Theme(data: _pickerTheme(context), child: child!),
    );
    if (date == null || !mounted) return null;

    final startTime = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: 'Start time',
      builder: (context, child) =>
          Theme(data: _pickerTheme(context), child: child!),
    );
    if (startTime == null || !mounted) return null;

    final endTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: (startTime.hour + 2) % 24,
        minute: startTime.minute,
      ),
      helpText: 'End time',
      builder: (context, child) =>
          Theme(data: _pickerTheme(context), child: child!),
    );
    if (endTime == null) return null;

    final start = DateTime(
      date.year,
      date.month,
      date.day,
      startTime.hour,
      startTime.minute,
    );
    final end = DateTime(
      date.year,
      date.month,
      date.day,
      endTime.hour,
      endTime.minute,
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
        backgroundColor: DetailColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: DetailColors.neutral,
          ),
        ),
        content: Text(
          body,
          style: const TextStyle(
            fontSize: 15,
            height: 1.5,
            color: DetailColors.secondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(fontSize: 15, color: DetailColors.secondary),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: DetailColors.reported,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(confirmLabel, style: const TextStyle(fontSize: 15)),
          ),
        ],
      ),
    );
    return ok ?? false;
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

  // Role & Status Actions

  List<_Action> _actions(IssueDetailData d) {
    if (d.issue.status == IssueStatus.resolved) {
      return [
        _Action(
          'Export PDF record',
          Icons.picture_as_pdf_outlined,
          () => _exportRecord(d),
        ),
      ];
    }
    if (!_isLandlord) return const [];
    switch (d.issue.status) {
      case IssueStatus.reported:
        return [
          _Action('Decline', Icons.close_rounded, _decline, primary: false),
          _Action('Acknowledge', Icons.check_rounded, _acknowledge),
        ];
      case IssueStatus.acknowledged:
        return [_Action('Propose time', Icons.event_outlined, _proposeTime)];
      case IssueStatus.scheduled:
        final asked = d.schedule?.status == ScheduleStatus.rescheduleRequested;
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
            ? 'Waiting for the $other to confirm'
            : 'Proposed by your $other';
      case ScheduleStatus.confirmed:
        return 'Confirmed by both parties';
      case ScheduleStatus.rescheduleRequested:
        return mine
            ? 'The $other asked for another time'
            : 'Waiting for the $other to propose a new time';
    }
  }

  // UI

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final actions = data == null ? const <_Action>[] : _actions(data);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _heroDark,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_heroDark, _heroMid],
            ),
          ),
          child: Column(
            children: [
              _heroHeader(data),
              if (_busy)
                const LinearProgressIndicator(
                  minHeight: 2,
                  color: Color(0xFFA5D6A7),
                  backgroundColor: _heroDark,
                ),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: DetailColors.background,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(30),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(30),
                    ),
                    child: Column(
                      children: [
                        Expanded(child: _sheetBody(data)),
                        if (actions.isNotEmpty) _actionBar(actions),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroHeader(IssueDetailData? data) {
    final issue = data?.issue;
    final unit = issue?.unitNumber;
    final ticket = (issue != null && issue.ticketNo.isNotEmpty)
        ? '#${issue.ticketNo}'
        : '';

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                Expanded(
                  child: Text(
                    ticket.isNotEmpty ? 'Issue $ticket' : 'Issue Details',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (data != null)
                  TextButton(
                    onPressed: () => _showRepairSummary(data),
                    child: const Text('Summary', style: TextStyle(color: Colors.white)),
                  ),
                PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: Colors.white,
                    size: 23,
                  ),
                  color: DetailColors.card,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onSelected: (value) async {
                    if (value == 'refresh') {
                      await _load(silent: true);
                    } else if (value == 'copy' && ticket.isNotEmpty) {
                      await Clipboard.setData(ClipboardData(text: ticket));
                      if (mounted) _toast('Copied $ticket');
                    }
                  },
                  itemBuilder: (_) => [
                    if (ticket.isNotEmpty)
                      const PopupMenuItem(
                        value: 'copy',
                        child: Text('Copy ticket ID'),
                      ),
                    const PopupMenuItem(
                      value: 'refresh',
                      child: Text('Refresh'),
                    ),
                  ],
                ),
              ],
            ),
            if (issue != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _cleanTitle(issue.title),
                      style: const TextStyle(
                        fontSize: 27,
                        height: 1.18,
                        letterSpacing: -0.4,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          _categoryName(issue.title),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                        if (unit != null && unit.isNotEmpty) ...[
                          Container(
                            width: 1,
                            height: 13,
                            margin: const EdgeInsets.symmetric(horizontal: 12),
                            color: Colors.white.withValues(alpha: 0.32),
                          ),
                          Icon(
                            Icons.home_outlined,
                            size: 16,
                            color: Colors.white.withValues(alpha: 0.82),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            unit,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _categoryName(String title) {
    final colonIndex = title.indexOf(':');
    return colonIndex > 0 && colonIndex < 24
        ? title.substring(0, colonIndex).trim()
        : 'Maintenance';
  }

  String _cleanTitle(String title) {
    final colonIndex = title.indexOf(':');
    if (colonIndex > 0 && colonIndex < 24) {
      final rest = title.substring(colonIndex + 1).trim();
      if (rest.isNotEmpty) return rest;
    }
    return title;
  }

  Widget _sheetBody(IssueDetailData? data) {
    if (data == null) {
      if (_error != null) return _errorView();
      return const Center(
        child: CircularProgressIndicator(color: DetailColors.primary),
      );
    }
    return RefreshIndicator(
      color: DetailColors.primary,
      onRefresh: () => _load(silent: true),
      child: data.issue.status == IssueStatus.reported
          ? _reportedSheet(data)
          : _tabbedSheet(data),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 42,
              color: DetailColors.tertiary,
            ),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                color: DetailColors.secondary,
              ),
            ),
            const SizedBox(height: 12),
            TextButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }

  Widget _reportedSheet(IssueDetailData d) {
    final issue = d.issue;
    final photos = _resolvePhotos(d.photos);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
      children: [
        if (photos.isNotEmpty) ...[
          GestureDetector(
            onTap: () => openPhotoLightbox(context, photos.first),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PhotoBox(
                      photos.first.url,
                      bytes: photos.first.bytes,
                      assetPath: photos.first.assetPath,
                    ),
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.zoom_in_rounded,
                              size: 15,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              photos.length == 1
                                  ? 'Tap to zoom'
                                  : '${photos.length} photos',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
        _summaryStrip(d),
        const SizedBox(height: 20),
        Text(
          issue.description,
          style: const TextStyle(
            fontSize: 16.5,
            height: 1.55,
            color: DetailColors.neutral,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Divider(height: 1, color: DetailColors.line),
        ),
        StatusTrail(steps: buildTrail(d)),
      ],
    );
  }

  Widget _summaryStrip(IssueDetailData d) {
    final issue = d.issue;
    final statusColor = issue.status.detailColor;
    final (
      urgencyColor,
      urgencyIcon,
      urgencyIconSize,
    ) = switch (issue.urgency) {
      Urgency.high => (
        const Color(0xFFB84A27),
        Icons.keyboard_double_arrow_up_rounded,
        18.0,
      ),
      Urgency.mid => (const Color(0xFFB87A00), Icons.drag_handle_rounded, 17.0),
      Urgency.low => (
        const Color(0xFF4F6B73),
        Icons.keyboard_double_arrow_down_rounded,
        18.0,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      decoration: BoxDecoration(
        color: DetailColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DetailColors.line, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 13,
            child: _summaryCell(
              label: 'STATUS',
              value: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        issue.status.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(width: 1, height: 34, color: DetailColors.line),
          Expanded(
            flex: 9,
            child: _summaryCell(
              label: 'PRIORITY',
              value: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(urgencyIcon, size: urgencyIconSize, color: urgencyColor),
                  const SizedBox(width: 3),
                  Text(
                    issue.urgency.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: urgencyColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(width: 1, height: 34, color: DetailColors.line),
          Expanded(
            flex: 10,
            child: _summaryCell(
              label: 'LOGGED',
              value: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 13.5,
                    color: DetailColors.tertiary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    fmtDate(issue.createdAt),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: DetailColors.neutral,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCell({required String label, required Widget value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: DetailColors.tertiary,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(height: 26, child: Center(child: value)),
      ],
    );
  }

  Widget _tabbedSheet(IssueDetailData d) {
    final issue = d.issue;
    final schedule = d.schedule;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
      children: [
        _summaryStrip(d),
        const SizedBox(height: 20),
        if (schedule != null && issue.status != IssueStatus.declined) ...[
          ScheduleCard(
            schedule: schedule,
            statusText: _scheduleStatusText(schedule),
            canRespond: _canRespond(d, schedule),
            busy: _busy,
            onConfirm: _confirmSchedule,
            onReschedule: _requestReschedule,
          ),
          const SizedBox(height: 20),
        ],
        _underlineTabs(),
        const SizedBox(height: 20),
        _tabContent(d),
      ],
    );
  }

  Widget _underlineTabs() {
    return Container(
      height: 50,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: DetailColors.surfaceVariant,
        borderRadius: BorderRadius.circular(99),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / _tabLabels.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: _tab * tabWidth,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _heroDark,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: [
                      BoxShadow(
                        color: _heroDark.withValues(alpha: 0.22),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < _tabLabels.length; i++)
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (_tab == i) return;
                          setState(() {
                            _prevTab = _tab;
                            _tab = i;
                          });
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOut,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 14.5,
                              fontWeight: _tab == i
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: _tab == i
                                  ? Colors.white
                                  : DetailColors.secondary,
                            ),
                            child: Text(_tabLabels[i]),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _tabContent(IssueDetailData d) {
    final goingRight = _tab >= _prevTab;
    final child = switch (_tab) {
      1 => KeyedSubtree(
        key: const ValueKey(1),
        child: PhotosTab(
          photos: _resolvePhotos(d.photos),
          onAddPhoto: _addPhoto,
          onTakePhoto: () => _pickAndUploadPhoto(ImageSource.camera),
          onUploadPhoto: () => _pickAndUploadPhoto(ImageSource.gallery),
        ),
      ),
      2 => KeyedSubtree(
        key: const ValueKey(2),
        child: NotesTab(notes: d.notes, onAdd: _addNote),
      ),
      _ => KeyedSubtree(
        key: const ValueKey(0),
        child: StatusTrail(steps: buildTrail(d)),
      ),
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        children: [...previousChildren, ?currentChild],
      ),
      transitionBuilder: (child, animation) {
        final isIncoming = child.key == ValueKey(_tab);
        final beginOffset = isIncoming
            ? Offset(goingRight ? 0.08 : -0.08, 0)
            : Offset(goingRight ? -0.08 : 0.08, 0);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: beginOffset,
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  Widget _actionBar(List<_Action> actions) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Row(
          children: [
            for (var i = 0; i < actions.length; i++)
              Expanded(
                flex: actions[i].primary ? 2 : 1,
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 10),
                  child: _actionButton(actions[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton(_Action action) {
    final onPressed = _busy ? null : action.onTap;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    const text = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

    return SizedBox(
      height: 54,
      child: action.primary
          ? FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(action.icon, size: 19),
              label: Text(action.label),
              style: FilledButton.styleFrom(
                backgroundColor: _heroDark,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: shape,
                textStyle: text,
              ),
            )
          : TextButton(
              onPressed: onPressed,
              style: TextButton.styleFrom(
                foregroundColor: DetailColors.secondary,
                shape: shape,
                textStyle: text,
              ),
              child: Text(action.label),
            ),
    );
  }
}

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
      backgroundColor: DetailColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Request another time',
        style: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: DetailColors.neutral,
        ),
      ),
      content: TextField(
        controller: _controller,
        maxLines: 3,
        style: const TextStyle(fontSize: 15.5),
        decoration: InputDecoration(
          hintText: 'Optional message, e.g. "I am free after 2 PM"',
          filled: true,
          fillColor: DetailColors.background,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: DetailColors.line),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(fontSize: 15, color: DetailColors.secondary),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: DetailColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Send', style: TextStyle(fontSize: 15)),
        ),
      ],
    );
  }
}

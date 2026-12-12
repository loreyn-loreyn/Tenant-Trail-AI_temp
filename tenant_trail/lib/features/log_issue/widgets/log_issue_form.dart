import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/repositories/issue_repository.dart';
import '../data/evidence_photo_compressor.dart';
import '../../../backend/models/enums.dart';
import '../../../backend/models/issue.dart';
import '../../issue_details/open_issue_details.dart';
import '../data/category_model_asset.dart';
import '../data/evidence_quality.dart';
import '../data/repair_text_signals.dart';
import '../data/repair_urgency.dart';
import '../data/similar_reports.dart';
import '../models/repair_issue.dart';
import '../models/rental_property.dart';
import 'evidence_camera_screen.dart';
import 'issue_form_fields.dart';
import 'issue_widgets.dart';

class LogIssueForm extends StatefulWidget {
  const LogIssueForm({
    super.key,
    this.initialDraft,
    this.initialDraftId,
    this.initialUploadedPhotoPaths = const {},
    this.initialRemotePhotos = const [],
    this.saveDraft,
    this.postIssue,
    this.createOrUpdateDraft,
    this.uploadDraftPhoto,
    this.uploadTrackedPhoto,
    this.deleteUploadedPhoto,
    this.publishDraft,
    this.deleteDraft,
    this.loadSavedDrafts,
    this.location,
    this.draftLocation,
    this.locationFieldBuilder,
    this.onPosted,
    this.onDraftDeleted,
    this.onDraftIdChanged,
    this.onDraftRestored,
    this.noLocationNotice,
    this.recoverLostEvidence = false,
    this.issueRepository,
    this.reporterRole,
  });

  final RepairIssueDraft? initialDraft;
  final String? initialDraftId;
  final Set<String> initialUploadedPhotoPaths;
  final List<RestoredDraftPhoto> initialRemotePhotos;
  final Future<void> Function(RepairIssueDraft)? saveDraft;
  final Future<void> Function(RepairIssue)? postIssue;
  final SaveIssueDraft? createOrUpdateDraft;
  final UploadIssuePhoto? uploadDraftPhoto;
  final UploadTrackedIssuePhoto? uploadTrackedPhoto;
  final DeleteIssuePhoto? deleteUploadedPhoto;
  final PublishIssueDraft? publishDraft;
  final DeleteIssueDraft? deleteDraft;
  final Future<List<LoadedIssueDraft>> Function()? loadSavedDrafts;
  final RentalLocationIds? location;
  final RentalLocationIds? draftLocation;
  final Widget Function(bool showError)? locationFieldBuilder;
  final VoidCallback? onPosted;
  final VoidCallback? onDraftDeleted;
  final ValueChanged<String>? onDraftIdChanged;
  final ValueChanged<RepairIssueDraft>? onDraftRestored;
  final String? noLocationNotice;
  final bool recoverLostEvidence;
  final IssueRepository? issueRepository;
  final UserRole? reporterRole;

  @override
  State<LogIssueForm> createState() => _LogIssueFormState();
}

class _EvidencePhoto {
  _EvidencePhoto.local(this.file, {this.uploaded = false}) : remotePhoto = null;

  _EvidencePhoto.remote(RestoredDraftPhoto remote)
    : file = null,
      remotePhoto = remote,
      uploaded = true,
      uploadedPhotoId = remote.id;

  final XFile? file;
  final RestoredDraftPhoto? remotePhoto;
  String? uploadedPhotoId;
  bool uploaded;
  bool failed = false;
}

class _LogIssueFormState extends State<LogIssueForm> {
  final _description = TextEditingController();
  final _scroll = ScrollController();
  final _picker = ImagePicker();
  final _photos = <_EvidencePhoto>[];
  List<LoadedIssueDraft> _availableDrafts = const [];
  String? _draftId;
  String? _category;
  IssueUrgencyChoice? _urgency;
  String? _publishError;
  bool _validate = false;
  bool _posting = false;
  bool _saving = false;
  bool _picking = false;
  bool _deleting = false;
  bool _removingPhoto = false;
  bool _suggestingCategory = false;
  bool _checkingSimilar = false;
  String? get _selectedUnitId => (widget.location ?? widget.draftLocation)?.unitId;

  bool get _busy =>
      _posting || _saving || _picking || _deleting || _removingPhoto;

  bool get _missingLocation =>
      widget.locationFieldBuilder != null && widget.location == null;

  @override
  void initState() {
    super.initState();
    _draftId = widget.initialDraftId;
    for (final remote in widget.initialRemotePhotos.take(
      IssuePhotos.maxPhotos,
    )) {
      _photos.add(_EvidencePhoto.remote(remote));
    }
    final draft = widget.initialDraft;
    if (draft != null) {
      _category = draft.category == 'Other' ? 'Others' : draft.category;
      _urgency = draft.urgency;
      _description.text = draft.description;
      for (final file in draft.photos.take(
        IssuePhotos.maxPhotos - _photos.length,
      )) {
        _photos.add(
          _EvidencePhoto.local(
            file,
            uploaded: widget.initialUploadedPhotoPaths.contains(file.path),
          ),
        );
      }
    }
    if (widget.recoverLostEvidence && Platform.isAndroid) _recoverPhotos();
    if (_draftId == null && widget.loadSavedDrafts != null) {
      _refreshSavedDrafts();
    }
  }

  Future<void> _refreshSavedDrafts() async {
    final load = widget.loadSavedDrafts;
    if (load == null) return;
    try {
      final drafts = await load();
      if (mounted) setState(() => _availableDrafts = drafts);
    } catch (_) {}
  }

  void _applyLoadedDraft(LoadedIssueDraft loaded) {
    setState(() {
      _draftId = loaded.issueId;
      _category = loaded.draft.category == 'Other'
          ? 'Others'
          : loaded.draft.category;
      _urgency = loaded.draft.urgency;
      _description.text = loaded.draft.description;
      _photos
        ..clear()
        ..addAll(
          loaded.remotePhotos
              .take(IssuePhotos.maxPhotos)
              .map(_EvidencePhoto.remote),
        )
        ..addAll(
          loaded.draft.photos
              .take(IssuePhotos.maxPhotos - loaded.remotePhotos.length)
              .map((file) => _EvidencePhoto.local(file)),
        );
      _publishError = null;
      _validate = false;
    });
    widget.onDraftIdChanged?.call(loaded.issueId);
    widget.onDraftRestored?.call(loaded.draft);
  }

  Future<void> _recoverPhotos() async {
    _picking = true;
    try {
      final response = await _picker.retrieveLostData();
      if (!mounted) return;
      final files = response.files;
      if (files != null) {
        setState(() {
          final existingPaths = _photos
              .map((photo) => photo.file?.path)
              .whereType<String>()
              .toSet();
          for (final file
              in files
                  .where((file) => existingPaths.add(file.path))
                  .take(IssuePhotos.maxPhotos - _photos.length)) {
            _photos.add(_EvidencePhoto.local(file));
          }
        });
      } else if (response.exception != null) {
        _feedback('Couldn\'t recover the photo. Please try adding it again.');
      }
    } catch (_) {
      if (mounted) {
        _feedback('Couldn\'t recover the photo. Please try adding it again.');
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  void dispose() {
    _description.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _feedback(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _suggestCategory() async {
    final description = _description.text.trim();
    if (_busy || _suggestingCategory || description.isEmpty) return;

    final draftId = _draftId;
    bool isCurrentReport() =>
        mounted &&
        !_busy &&
        _draftId == draftId &&
        _description.text.trim() == description;

    FocusScope.of(context).unfocus();
    setState(() => _suggestingCategory = true);
    try {
      final suggester = await loadCategoryModel();
      final category = suggester.suggest(description);
      if (!mounted || !isCurrentReport()) return;
      if (category == null) {
        final clues = repairCategoryClues(description);
        if (clues.length > 1) {
          final choice = await _choosePossibleCategory(clues);
          if (choice != null && isCurrentReport()) {
            setState(() => _category = choice);
          }
        } else {
          _feedback('No AI suggestion. Choose a category manually.');
        }
        return;
      }

      final apply = await _confirmChoice(
        title: 'AI category suggestion',
        message: category,
        action: 'Apply category',
      );
      if (apply && isCurrentReport()) {
        setState(() => _category = category);
      }
    } catch (_) {
      if (isCurrentReport()) {
        _feedback('AI suggestions are unavailable. Choose a category manually.');
      }
    } finally {
      if (mounted) setState(() => _suggestingCategory = false);
    }
  }

  Future<String?> _choosePossibleCategory(Set<String> categories) =>
      showDialog<String>(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: const Text('Which issue are you reporting?'),
          children: [
            for (final category in categories)
              SimpleDialogOption(
                onPressed: () => Navigator.of(dialogContext).pop(category),
                child: Text(category),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Choose manually'),
            ),
          ],
        ),
      );

  Future<bool> _confirmChoice({
    required String title,
    required String message,
    required String action,
    String cancel = 'Cancel',
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _reviewUrgency() async {
    final description = _description.text.trim();
    final draftId = _draftId;
    if (_busy || description.isEmpty) return;

    FocusScope.of(context).unfocus();
    final suggestion = repairUrgencySuggestion(description);
    if (suggestion == null) {
      _feedback('No clear urgency clue. Choose an urgency based on what you observed.');
      return;
    }
    if (_urgency == IssueUrgencyChoice.high &&
        suggestion.level != IssueUrgencyChoice.high) {
      _feedback('Your selected High urgency has been kept.');
      return;
    }
    final label = switch (suggestion.level) {
      IssueUrgencyChoice.low => 'Low',
      IssueUrgencyChoice.mid => 'Mid',
      IssueUrgencyChoice.high => 'High',
    };
    final apply = await _confirmChoice(
      title: 'Suggested urgency: $label',
      message: 'Your description mentions “${suggestion.cue}”. Review the suggestion based on what you observed.',
      action: 'Apply urgency',
    );
    if (apply && mounted && !_busy && _draftId == draftId &&
        _description.text.trim() == description) {
      setState(() => _urgency = suggestion.level);
    }
  }

  Future<void> _checkSimilarReports() async {
    final description = _description.text.trim();
    final unitId = _selectedUnitId;
    final repository = widget.issueRepository;
    final role = widget.reporterRole;
    if (_busy || _checkingSimilar || description.isEmpty ||
        unitId == null || repository == null || role == null) {
      return;
    }

    final draftId = _draftId;
    bool isCurrentReport() =>
        mounted && !_busy && _selectedUnitId == unitId &&
        _draftId == draftId && _description.text.trim() == description;
    FocusScope.of(context).unfocus();
    setState(() => _checkingSimilar = true);
    try {
      final matches = await findSimilarOpenReports(
        repository,
        unitId: unitId,
        description: description,
      );
      if (!mounted || !isCurrentReport()) return;
      if (matches.isEmpty) {
        _feedback('No similar open reports found in the recent history for this unit.');
        return;
      }
      final selected = await showDialog<Issue>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Possible duplicate reports'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Open a report to compare, or continue with this report.'),
                for (final match in matches)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(match.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(match.status.label),
                    onTap: () => Navigator.of(dialogContext).pop(match),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Continue report'),
            ),
          ],
        ),
      );
      if (selected != null && mounted && isCurrentReport()) {
        await openIssueDetails(context: context, issueId: selected.id, role: role);
      }
    } catch (_) {
      if (isCurrentReport()) _feedback('Couldn’t check similar reports. You can still continue.');
    } finally {
      if (mounted) setState(() => _checkingSimilar = false);
    }
  }

  RepairIssueDraft _buildDraftSnapshot() {
    final location = widget.draftLocation ?? widget.location;
    return (
      propertyId: location?.propertyId,
      unitId: location?.unitId,
      category: _category,
      urgency: _urgency,
      description: _description.text,
      photos: List.unmodifiable([for (final photo in _photos) ?photo.file]),
    );
  }

  void _clearFormState() {
    _draftId = null;
    _category = null;
    _urgency = null;
    _description.clear();
    _photos.clear();
    _publishError = null;
    _validate = false;
  }

  Future<void> _addEvidence({required bool capture}) async {
    if (_busy || _photos.length >= IssuePhotos.maxPhotos) return;
    FocusScope.of(context).unfocus();
    setState(() => _picking = true);
    try {
      final photo = capture
          ? await Navigator.of(context).push<XFile>(
              MaterialPageRoute(builder: (_) => const EvidenceCameraScreen()),
            )
          : await _picker.pickImage(
              source: ImageSource.gallery,
              maxWidth: 1920,
              maxHeight: 1920,
              requestFullMetadata: false,
            );
      if (mounted && photo != null) {
        final quality = await checkEvidenceQuality(photo);
        if (!mounted) return;
        if (quality != null) {
          final keep = await _confirmChoice(
            title: 'Check photo quality',
            message: switch (quality) {
              EvidenceQuality.dark => 'This photo looks very dark. A brighter photo may show the issue more clearly.',
              EvidenceQuality.lowDetail => 'This photo has little visible detail. A sharper photo may make the issue easier to see.',
            },
            action: 'Keep photo',
            cancel: 'Choose another',
          );
          if (!keep || !mounted) return;
        }
        if (_photos.length >= IssuePhotos.maxPhotos) return;
        setState(() {
          _photos.add(_EvidencePhoto.local(photo));
          _publishError = null;
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        _feedback(switch (error.code) {
          'photo_access_denied' || 'photo_access_restricted' =>
            'Photo access is unavailable. Check your device settings.',
          _ => _pickerError(capture),
        });
      }
    } catch (_) {
      if (mounted) _feedback(_pickerError(capture));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  String _pickerError(bool capture) => capture
      ? 'Couldn\'t capture a photo. Please try again.'
      : 'Couldn\'t select an image. Please try again.';

  Future<void> _removePhotoAt(int index) async {
    if (_busy || index < 0 || index >= _photos.length) return;
    final entry = _photos[index];
    final draftId = _draftId;
    final photoId = entry.uploadedPhotoId;
    final deletePhoto = widget.deleteUploadedPhoto;

    if (entry.uploaded &&
        draftId != null &&
        photoId != null &&
        deletePhoto != null) {
      setState(() => _removingPhoto = true);
      try {
        await deletePhoto(draftId, photoId);
      } on IssueRepositoryException catch (error) {
        if (mounted) _feedback(error.message);
        if (mounted) setState(() => _removingPhoto = false);
        return;
      } catch (_) {
        if (mounted) {
          _feedback('Couldn\'t remove the uploaded photo. Please try again.');
        }
        if (mounted) setState(() => _removingPhoto = false);
        return;
      }
      if (!mounted) return;
      _removingPhoto = false;
    }

    setState(() {
      _photos.removeAt(index);
      if (_photos.every((photo) => !photo.failed)) {
        _publishError = null;
      }
    });
    if (_publishError == null) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    }
  }

  Future<void> _saveDraft() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final upsert = widget.createOrUpdateDraft;
    final legacySave = widget.saveDraft;
    if (upsert == null && legacySave == null) {
      _feedback('Draft saving is currently unavailable.');
      return;
    }
    setState(() => _saving = true);
    try {
      final snapshot = _buildDraftSnapshot();
      if (upsert != null) {
        final issueId = await upsert(snapshot, issueId: _draftId);
        if (!mounted) return;
        setState(() => _draftId = issueId);
        widget.onDraftIdChanged?.call(issueId);
        await _refreshSavedDrafts();
      } else {
        await legacySave!(snapshot);
      }
      if (mounted) _feedback('Draft saved.');
    } on IssueRepositoryException catch (error) {
      if (mounted) _feedback(error.message);
    } catch (_) {
      if (mounted) _feedback('Couldn\'t save the draft. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteDraft() async {
    final draftId = _draftId;
    final delete = widget.deleteDraft;
    if (_busy || draftId == null || delete == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _deleting = true);
    try {
      await delete(draftId);
      if (!mounted) return;
      setState(_clearFormState);
      widget.onDraftDeleted?.call();
      await _refreshSavedDrafts();
      _scroll.jumpTo(0);
      _feedback('Draft deleted.');
    } on IssueRepositoryException catch (error) {
      if (mounted) _feedback(error.message);
    } catch (_) {
      if (mounted) _feedback('Couldn\'t delete the draft. Please try again.');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _post() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final location = widget.location;
    final category = _category;
    final urgency = _urgency;
    final description = _description.text.trim();
    if (_missingLocation ||
        category == null ||
        urgency == null ||
        IssueDescriptionField.errorFor(description) != null) {
      setState(() => _validate = true);
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
      return;
    }
    setState(() {
      _validate = false;
      _publishError = null;
    });

    final upsert = widget.createOrUpdateDraft;
    final publish = widget.publishDraft;
    if (upsert != null && publish != null) {
      await _postWithDraftLifecycle(upsert: upsert, publish: publish);
      return;
    }

    final post = widget.postIssue;
    if (post == null) {
      _feedback('Timeline posting is currently unavailable.');
      return;
    }
    if (location == null) {
      _feedback(
        widget.noLocationNotice ?? 'Your rental unit is unavailable. Please try again once it is linked to your account.',
      );
      return;
    }
    setState(() => _posting = true);
    try {
      await post(
        RepairIssue(
          propertyId: location.propertyId,
          unitId: location.unitId,
          category: category,
          urgency: urgency,
          description: description,
          photos: [for (final photo in _photos) ?photo.file],
          postedAt: DateTime.now().toUtc(),
        ),
      );
      if (!mounted) return;
      widget.onPosted?.call();
      setState(_clearFormState);
      _scroll.jumpTo(0);
      _feedback('Report posted to Timeline.');
    } catch (_) {
      if (mounted) _feedback('Couldn\'t post the report. Please try again.');
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _postWithDraftLifecycle({
    required SaveIssueDraft upsert,
    required PublishIssueDraft publish,
  }) async {
    final location = widget.location;
    if (location == null) {
      _feedback(
        widget.noLocationNotice ?? 'Your rental unit is unavailable. Please try again once it is linked to your account.',
      );
      return;
    }

    setState(() => _posting = true);
    try {
      final String issueId;
      try {
        issueId = await upsert(_buildDraftSnapshot(), issueId: _draftId);
      } on IssueRepositoryException catch (error) {
        if (mounted) {
          setState(() => _publishError = error.message);
          _feedback(error.message);
        }
        return;
      } catch (_) {
        if (mounted) {
          setState(
            () => _publishError =
                'Couldn\'t save the draft before posting. Please try again.',
          );
          _feedback('Couldn\'t post the report. Please try again.');
        }
        return;
      }

      if (!mounted) return;
      setState(() => _draftId = issueId);
      widget.onDraftIdChanged?.call(issueId);

      final pending = _photos
          .where((photo) => !photo.uploaded && photo.file != null)
          .toList();
      if (pending.isNotEmpty) {
        final uploadTracked = widget.uploadTrackedPhoto;
        final uploadLegacy = widget.uploadDraftPhoto;
        if (uploadTracked == null && uploadLegacy == null) {
          setState(() {
            for (final photo in pending) {
              photo.failed = true;
            }
            _publishError =
                'Photo upload is unavailable. Your draft was saved.';
          });
          _feedback('Photo upload is unavailable. Your draft was saved.');
          return;
        }

        for (final entry in pending) {
          if (!mounted) return;
          setState(() => entry.failed = false);
          try {
            if (uploadTracked != null) {
              final photoId = await uploadTracked(issueId, entry.file!);
              if (!mounted) return;
              entry.uploadedPhotoId = photoId;
            } else {
              await uploadLegacy!(issueId, entry.file!);
              if (!mounted) return;
            }
            setState(() {
              entry.uploaded = true;
              entry.failed = false;
            });
          } on PhotoCompressionException catch (error) {
            if (!mounted) return;
            setState(() {
              entry.failed = true;
              _publishError =
                  '${error.message} Your draft is saved—retry or remove the photo to post.';
            });
            _feedback(_publishError!);
            return;
          } catch (_) {
            if (!mounted) return;
            setState(() {
              entry.failed = true;
              _publishError = 'Some photos failed to upload. Your draft is saved—retry to post.';
            });
            _feedback(
              'Some photos failed to upload. Your draft is saved—retry to post.',
            );
            return;
          }
        }
      }

      try {
        await publish(issueId);
      } on IssueRepositoryException catch (error) {
        if (mounted) {
          setState(() => _publishError = error.message);
          _feedback(error.message);
        }
        return;
      } catch (_) {
        if (mounted) {
          setState(
            () => _publishError = 'Your draft and photos are saved, but posting failed. Please retry.',
          );
          _feedback('Couldn\'t post the report. Please try again.');
        }
        return;
      }

      if (!mounted) return;
      widget.onPosted?.call();
      setState(_clearFormState);
      await _refreshSavedDrafts();
      _scroll.jumpTo(0);
      _feedback('Report posted to Timeline.');
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Widget _buildThumbnail(_EvidencePhoto photo) {
    if (photo.file case final file?) {
      return Image.file(
        File(file.path),
        fit: BoxFit.cover,
        cacheWidth: 384,
        errorBuilder: (_, _, _) => const Center(
          child: Icon(Icons.broken_image_outlined, color: issueMuted),
        ),
      );
    }
    final signedUrl = photo.remotePhoto?.signedUrl;
    if (signedUrl != null &&
        (signedUrl.startsWith('http://') || signedUrl.startsWith('https://'))) {
      return Image.network(
        signedUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Center(child: Icon(Icons.photo_outlined, color: issueGreen)),
      );
    }
    return const Center(child: Icon(Icons.photo_outlined, color: issueGreen));
  }

  @override
  Widget build(BuildContext context) {
    final failedIndices = <int>{
      for (var i = 0; i < _photos.length; i++)
        if (_photos[i].failed) i,
    };
    final uploadedIndices = <int>{
      for (var i = 0; i < _photos.length; i++)
        if (_photos[i].uploaded) i,
    };

    final isLandlord = widget.locationFieldBuilder != null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: issueBackground,
        appBar: AppBar(
          toolbarHeight: 64,
          backgroundColor: issueHeroDark,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          leading: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: 'Back',
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          title: Semantics(
            header: true,
            child: Text(
              isLandlord ? 'Log Maintenance' : 'Report an Issue',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
          actions: [
            IconButton(
              onPressed: _busy ? null : _saveDraft,
              tooltip: 'Save draft',
              icon: const Icon(
                Icons.bookmark_border_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: 6),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _description,
              builder: (context, value, _) {
                final total = isLandlord ? 4 : 3;
                var done = 0;
                if (isLandlord && widget.location != null) done++;
                if (_category != null) done++;
                if (_urgency != null) done++;
                if (IssueDescriptionField.errorFor(value.text) == null) done++;
                final progress = done / total;
                return LinearProgressIndicator(
                  value: progress,
                  minHeight: 3,
                  color: const Color(0xFF7FD19C),
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                );
              },
            ),
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: SingleChildScrollView(
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
                    child: AbsorbPointer(
                      absorbing: _posting || _deleting || _removingPhoto,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.noLocationNotice case final notice?)
                            if (widget.location == null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: Semantics(
                                  liveRegion: true,
                                  child: IssueNotice(notice, isError: true),
                                ),
                              ),
                          if (_draftId == null && _availableDrafts.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: IssueNotice(
                                'You have ${_availableDrafts.length} saved '
                                '${_availableDrafts.length == 1 ? 'draft' : 'drafts'}.',
                                compact: true,
                                action: TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _applyLoadedDraft(
                                          _availableDrafts.first,
                                        ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: issueGreen,
                                    minimumSize: const Size(0, 36),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                  ),
                                  child: const Text(
                                    'Resume',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (_draftId != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: IssueNotice(
                                'Draft saved',
                                compact: true,
                                action: widget.deleteDraft == null
                                    ? null
                                    : TextButton(
                                        onPressed: _busy ? null : _deleteDraft,
                                        style: TextButton.styleFrom(
                                          foregroundColor: issueError,
                                          minimumSize: const Size(0, 36),
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                        ),
                                        child: const Text(
                                          'Delete draft',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                          if (_publishError case final publishError?)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Semantics(
                                liveRegion: true,
                                child: IssueNotice(
                                  publishError,
                                  isError: true,
                                  action: TextButton(
                                    onPressed: _busy ? null : _post,
                                    style: TextButton.styleFrom(
                                      foregroundColor: issueError,
                                      minimumSize: const Size(0, 36),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                    ),
                                    child: const Text(
                                      'Retry',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (_validate)
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _description,
                              builder: (context, value, _) {
                                if (!_missingLocation &&
                                    _category != null &&
                                    _urgency != null &&
                                    IssueDescriptionField.errorFor(
                                          value.text,
                                        ) ==
                                        null) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: Semantics(
                                    liveRegion: true,
                                    child: const IssueNotice(
                                      'Review the highlighted fields before posting.',
                                      isError: true,
                                    ),
                                  ),
                                );
                              },
                            ),
                          if (widget.locationFieldBuilder
                              case final buildLocation?) ...[
                            buildLocation(_validate && _missingLocation),
                            const SizedBox(height: 24),
                          ],
                          IssueCategoryField(
                            compact: true,
                            otherLabel: 'Others',
                            value: _category,
                            onChanged: (value) =>
                                setState(() => _category = value),
                            showError: _validate && _category == null,
                          ),
                          const SizedBox(height: 24),
                          IssueUrgencyField(
                            value: _urgency,
                            onChanged: (value) =>
                                setState(() => _urgency = value),
                            showError: _validate && _urgency == null,
                            horizontal: true,
                          ),
                          const SizedBox(height: 28),
                          IssueDescriptionField(
                            controller: _description,
                            validate: _validate,
                            counterInside: true,
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _description,
                              builder: (context, value, _) {
                                final canReview = !_busy && value.text.trim().isNotEmpty;
                                return Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton.icon(
                                      onPressed: canReview && !_suggestingCategory
                                          ? _suggestCategory
                                          : null,
                                      icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                                      label: Text(
                                        _suggestingCategory
                                            ? 'Checking category…'
                                            : 'Suggest category with AI',
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: canReview ? _reviewUrgency : null,
                                      child: const Text('Review urgency'),
                                    ),
                                    if (widget.issueRepository != null && widget.reporterRole != null)
                                      TextButton(
                                        onPressed: canReview && !_checkingSimilar && _selectedUnitId != null
                                            ? _checkSimilarReports
                                            : null,
                                        child: Text(_checkingSimilar
                                            ? 'Checking reports…'
                                            : 'Check similar reports'),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 28),
                          IssuePhotos(
                            thumbnails: [
                              for (final photo in _photos)
                                _buildThumbnail(photo),
                            ],
                            failedIndices: failedIndices,
                            uploadedIndices: uploadedIndices,
                            onGallery: () => _addEvidence(capture: false),
                            onCamera: () => _addEvidence(capture: true),
                            onRemove: _removePhotoAt,
                            busy: _busy,
                          ),
                          const SizedBox(height: 20),
                          const IssueNotice(
                            'Date and time are added automatically when you post. Posted reports cannot be edited.',
                            compact: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (MediaQuery.viewInsetsOf(context).bottom == 0)
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: issueBorder, width: 1)),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _busy ? null : _post,
                            style: FilledButton.styleFrom(
                              backgroundColor: issueHeroDark,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 54),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              padding: const EdgeInsets.all(14),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_posting)
                                  const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                else
                                  const Icon(Icons.send_rounded, size: 19),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _posting ? 'Posting…' : 'Post to Timeline',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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

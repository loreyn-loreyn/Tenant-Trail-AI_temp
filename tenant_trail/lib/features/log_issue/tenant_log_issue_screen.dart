import 'package:material_ui/material_ui.dart';

import '../../backend/models/enums.dart';
import '../../backend/repositories/issue_repository.dart';
import 'data/evidence_photo_compressor.dart';
import 'data/log_issue_repository_adapter.dart';
import 'models/rental_property.dart';
import 'models/repair_issue.dart';
import 'widgets/log_issue_form.dart';

class TenantLogIssueScreen extends StatefulWidget {
  const TenantLogIssueScreen({
    super.key,
    this.rentalLocation,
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
    this.compressPhoto,
    this.onDraftDeleted,
    this.onDraftIdChanged,
  });

  final RentalLocationIds? rentalLocation;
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
  final CompressEvidencePhoto? compressPhoto;
  final VoidCallback? onDraftDeleted;
  final ValueChanged<String>? onDraftIdChanged;

  @override
  State<TenantLogIssueScreen> createState() => _TenantLogIssueScreenState();
}

class _TenantLogIssueScreenState extends State<TenantLogIssueScreen> {
  static const _noLinkedUnitMessage =
      'Your tenant account has no linked rental unit.';

  IssueRepository? _repository;
  RentalLocationIds? _resolvedLocation;
  RentalLocationIds? _restoredDraftLocation;
  String? _noLocationNotice;
  Future<RentalLocationIds?>? _pendingResolution;
  bool _initialized = false;

  bool get _hasExplicitLifecycleCallbacks =>
      LogIssueRepositoryAdapter.hasExplicitLifecycleCallbacks(
        saveDraft: widget.saveDraft,
        postIssue: widget.postIssue,
        createOrUpdateDraft: widget.createOrUpdateDraft,
        publishDraft: widget.publishDraft,
      );

  RentalLocationIds? get _effectiveLocation =>
      widget.rentalLocation ?? _resolvedLocation ?? _restoredDraftLocation;

  @override
  void initState() {
    super.initState();
    final initialUnitId = widget.initialDraft?.unitId?.trim();
    if (initialUnitId != null && initialUnitId.isNotEmpty) {
      _restoredDraftLocation = (
        propertyId: widget.initialDraft?.propertyId ?? '',
        unitId: initialUnitId,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    if (!_hasExplicitLifecycleCallbacks) {
      _repository = LogIssueRepositoryAdapter.maybeResolveRepository(context);
      if (widget.rentalLocation == null && _repository != null) {
        _pendingResolution = _resolveTenantLocation(_repository!);
      }
    }
  }

  Future<RentalLocationIds?> _resolveTenantLocation(
    IssueRepository repository,
  ) async {
    try {
      final unitId = await LogIssueRepositoryAdapter.resolveTenantUnitId(
        repository,
      );
      if (unitId != null && unitId.trim().isNotEmpty) {
        final location = (propertyId: '', unitId: unitId.trim());
        if (mounted) {
          setState(() {
            _resolvedLocation = location;
            _noLocationNotice = null;
          });
        }
        return location;
      }
      if (mounted && _restoredDraftLocation == null) {
        setState(() => _noLocationNotice = _noLinkedUnitMessage);
      }
      return null;
    } on IssueRepositoryException catch (error) {
      if (mounted && _restoredDraftLocation == null) {
        setState(() => _noLocationNotice = error.message);
      }
      return null;
    } catch (_) {
      if (mounted && _restoredDraftLocation == null) {
        setState(() => _noLocationNotice = _noLinkedUnitMessage);
      }
      return null;
    }
  }

  Future<String> _saveDraftWithRepository(
    IssueRepository repository,
    RepairIssueDraft draft, {
    String? issueId,
  }) async {
    var effectiveDraft = draft;
    if ((effectiveDraft.unitId ?? '').trim().isEmpty) {
      final location =
          _effectiveLocation ??
          await (_pendingResolution ??= _resolveTenantLocation(repository));
      if (location != null) {
        effectiveDraft = (
          propertyId: location.propertyId,
          unitId: location.unitId,
          category: draft.category,
          urgency: draft.urgency,
          description: draft.description,
          photos: draft.photos,
        );
      }
    }
    return LogIssueRepositoryAdapter.saveDraft(
      repository,
      effectiveDraft,
      issueId: issueId,
      isTenant: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = _repository;
    final bindings = repository == null
        ? null
        : LogIssueRepositoryAdapter.bindLifecycle(
            repository,
            compress: widget.compressPhoto ?? compressEvidencePhoto,
            isTenant: true,
            saveDraftOverride: (draft, {issueId}) =>
                _saveDraftWithRepository(repository, draft, issueId: issueId),
          );
    final location = _effectiveLocation;

    return LogIssueForm(
      issueRepository: repository,
      reporterRole: UserRole.tenant,
      location: location,
      draftLocation: location,
      noLocationNotice: location == null ? _noLocationNotice : null,
      initialDraft: widget.initialDraft,
      initialDraftId: widget.initialDraftId,
      initialUploadedPhotoPaths: widget.initialUploadedPhotoPaths,
      initialRemotePhotos: widget.initialRemotePhotos,
      saveDraft: widget.saveDraft,
      postIssue: widget.postIssue,
      createOrUpdateDraft:
          widget.createOrUpdateDraft ?? bindings?.createOrUpdateDraft,
      uploadDraftPhoto: widget.uploadDraftPhoto,
      uploadTrackedPhoto:
          widget.uploadTrackedPhoto ?? bindings?.uploadTrackedPhoto,
      deleteUploadedPhoto:
          widget.deleteUploadedPhoto ?? bindings?.deleteUploadedPhoto,
      publishDraft: widget.publishDraft ?? bindings?.publishDraft,
      deleteDraft: widget.deleteDraft ?? bindings?.deleteDraft,
      loadSavedDrafts: widget.loadSavedDrafts ?? bindings?.loadSavedDrafts,
      onDraftDeleted: () {
        setState(() {
          _restoredDraftLocation = null;
          if (_effectiveLocation == null && _repository != null) {
            _noLocationNotice = _noLinkedUnitMessage;
          }
        });
        widget.onDraftDeleted?.call();
      },
      onDraftIdChanged: widget.onDraftIdChanged,
      onDraftRestored: (draft) {
        final unitId = draft.unitId?.trim();
        if (unitId != null && unitId.isNotEmpty) {
          setState(() {
            _restoredDraftLocation = (
              propertyId: draft.propertyId ?? '',
              unitId: unitId,
            );
            _noLocationNotice = null;
          });
        }
      },
    );
  }
}

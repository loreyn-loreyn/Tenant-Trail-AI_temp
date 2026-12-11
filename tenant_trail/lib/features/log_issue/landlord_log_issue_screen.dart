import 'package:material_ui/material_ui.dart';

import '../../backend/models/enums.dart';
import '../../backend/repositories/issue_repository.dart';
import 'data/evidence_photo_compressor.dart';
import 'data/log_issue_repository_adapter.dart';
import 'models/rental_property.dart';
import 'models/repair_issue.dart';
import 'widgets/log_issue_form.dart';
import 'widgets/property_unit_field.dart';

class LandlordLogIssueScreen extends StatefulWidget {
  const LandlordLogIssueScreen({
    super.key,
    required this.loadProperties,
    this.saveDraft,
    this.postIssue,
    this.initialDraft,
    this.initialDraftId,
    this.initialUploadedPhotoPaths = const {},
    this.initialRemotePhotos = const [],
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
    this.recoverLostEvidence = true,
  });

  final LoadRentalProperties loadProperties;
  final Future<void> Function(RepairIssueDraft)? saveDraft;
  final Future<void> Function(RepairIssue)? postIssue;
  final RepairIssueDraft? initialDraft;
  final String? initialDraftId;
  final Set<String> initialUploadedPhotoPaths;
  final List<RestoredDraftPhoto> initialRemotePhotos;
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
  final bool recoverLostEvidence;

  @override
  State<LandlordLogIssueScreen> createState() => _LandlordLogIssueScreenState();
}

class _LandlordLogIssueScreenState extends State<LandlordLogIssueScreen> {
  PropertyUnitSelection? _location;
  bool _useDraftLocation = true;
  String? _restoredUnitId;

  @override
  void initState() {
    super.initState();
    final propertyId = widget.initialDraft?.propertyId;
    final unitId = widget.initialDraft?.unitId;
    if (unitId != null) {
      _restoredUnitId = unitId;
      _restoreLocation(propertyId, unitId);
    }
  }

  Future<void> _restoreLocation(String? propertyId, String unitId) async {
    try {
      final properties = await widget.loadProperties();
      if (!mounted || !_useDraftLocation) return;
      final candidates = propertyId == null
          ? properties
          : properties.where((item) => item.id == propertyId);
      for (final property in candidates) {
        for (final unit in property.units.where((item) => item.id == unitId)) {
          setState(() => _location = (property: property, unit: unit));
          return;
        }
      }
    } catch (_) {}
  }

  RentalLocationIds? get _draftLocation {
    if (!_useDraftLocation) return null;
    final propertyId = widget.initialDraft?.propertyId ?? '';
    final unitId = _restoredUnitId ?? widget.initialDraft?.unitId;
    return unitId == null ? null : (propertyId: propertyId, unitId: unitId);
  }

  void _clearLocation() => setState(() {
    _useDraftLocation = false;
    _location = null;
    _restoredUnitId = null;
  });

  @override
  Widget build(BuildContext context) {
    final hasExplicit = LogIssueRepositoryAdapter.hasExplicitLifecycleCallbacks(
      saveDraft: widget.saveDraft,
      postIssue: widget.postIssue,
      createOrUpdateDraft: widget.createOrUpdateDraft,
      publishDraft: widget.publishDraft,
    );
    final IssueRepository? repository = hasExplicit
        ? null
        : LogIssueRepositoryAdapter.maybeResolveRepository(context);
    final bindings = repository == null
        ? null
        : LogIssueRepositoryAdapter.bindLifecycle(
            repository,
            compress: widget.compressPhoto ?? compressEvidencePhoto,
          );

    final selection = _location;
    final location = selection == null
        ? null
        : (propertyId: selection.property.id, unitId: selection.unit.id);
    return LogIssueForm(
      issueRepository: repository,
      reporterRole: UserRole.landlord,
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
      location: location,
      draftLocation: location ?? _draftLocation,
      recoverLostEvidence: widget.recoverLostEvidence,
      locationFieldBuilder: (showError) => PropertyUnitField(
        loadProperties: widget.loadProperties,
        value: selection,
        showError: showError,
        onChanged: (value) => setState(() {
          _useDraftLocation = false;
          _location = value;
        }),
      ),
      onPosted: _clearLocation,
      onDraftDeleted: () {
        _clearLocation();
        widget.onDraftDeleted?.call();
      },
      onDraftIdChanged: widget.onDraftIdChanged,
      onDraftRestored: (draft) {
        final unitId = draft.unitId;
        if (unitId != null && unitId.isNotEmpty) {
          setState(() {
            _useDraftLocation = true;
            _restoredUnitId = unitId;
          });
          _restoreLocation(draft.propertyId, unitId);
        }
      },
    );
  }
}

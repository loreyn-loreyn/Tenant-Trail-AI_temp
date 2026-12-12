import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/models/enums.dart';
import '../../../backend/models/issue.dart';
import '../../../backend/providers.dart';
import '../../../backend/repositories/issue_repository.dart';
import '../models/repair_issue.dart';
import 'evidence_photo_compressor.dart';

typedef LogIssueLifecycleBindings = ({
  SaveIssueDraft createOrUpdateDraft,
  UploadTrackedIssuePhoto uploadTrackedPhoto,
  DeleteIssuePhoto deleteUploadedPhoto,
  PublishIssueDraft publishDraft,
  DeleteIssueDraft deleteDraft,
  Future<List<LoadedIssueDraft>> Function() loadSavedDrafts,
});

class LogIssueRepositoryAdapter {
  const LogIssueRepositoryAdapter._();

  static bool hasExplicitLifecycleCallbacks({
    Future<void> Function(RepairIssueDraft)? saveDraft,
    Future<void> Function(RepairIssue)? postIssue,
    SaveIssueDraft? createOrUpdateDraft,
    PublishIssueDraft? publishDraft,
  }) =>
      saveDraft != null ||
      postIssue != null ||
      createOrUpdateDraft != null ||
      publishDraft != null;

  static LogIssueLifecycleBindings bindLifecycle(
    IssueRepository repository, {
    CompressEvidencePhoto compress = compressEvidencePhoto,
    SaveIssueDraft? saveDraftOverride,
    bool isTenant = false,
  }) => (
    createOrUpdateDraft:
        saveDraftOverride ??
        (draft, {issueId}) =>
            saveDraft(repository, draft, issueId: issueId, isTenant: isTenant),
    uploadTrackedPhoto: (issueId, photo) =>
        compressAndUploadPhoto(repository, issueId, photo, compress: compress),
    deleteUploadedPhoto: (issueId, photoId) =>
        deletePhoto(repository, issueId, photoId),
    publishDraft: (issueId) => publishDraft(repository, issueId),
    deleteDraft: (issueId) => deleteDraft(repository, issueId),
    loadSavedDrafts: () => listDrafts(repository),
  );

  static IssueRepository? maybeResolveRepository(BuildContext context) {
    try {
      return ProviderScope.containerOf(
        context,
        listen: false,
      ).read(issueRepositoryProvider);
    } catch (_) {
      return null;
    }
  }

  static Urgency toBackendUrgency(IssueUrgencyChoice choice) =>
      switch (choice) {
        IssueUrgencyChoice.low => Urgency.low,
        IssueUrgencyChoice.mid => Urgency.mid,
        IssueUrgencyChoice.high => Urgency.high,
      };

  static IssueUrgencyChoice toFrontendUrgency(Urgency urgency) =>
      switch (urgency) {
        Urgency.low => IssueUrgencyChoice.low,
        Urgency.mid => IssueUrgencyChoice.mid,
        Urgency.high => IssueUrgencyChoice.high,
      };

  static Future<String?> resolveTenantUnitId(IssueRepository repository) =>
      repository.getTenantUnitId();

  static Future<String> saveDraft(
    IssueRepository repository,
    RepairIssueDraft draft, {
    String? issueId,
    bool isTenant = false,
  }) async {
    final unitId = draft.unitId?.trim() ?? '';
    if (unitId.isEmpty) {
      throw IssueValidationException(
        isTenant
            ? 'Your tenant account has no linked rental unit.'
            : 'Please select a property or unit before saving a draft.',
      );
    }
    final urgency = draft.urgency;
    if (urgency == null) {
      throw const IssueValidationException(
        'Please choose an urgency level before saving a draft.',
      );
    }

    final saved = await repository.saveDraft(
      IssueDraftInput(
        issueId: issueId,
        unitId: unitId,
        title: deriveIssueTitle(
          category: draft.category,
          description: draft.description,
        ),
        category: (draft.category ?? '').trim(),
        urgency: toBackendUrgency(urgency),
        description: draft.description,
      ),
    );
    return saved.id;
  }

  static Future<String> compressAndUploadPhoto(
    IssueRepository repository,
    String issueId,
    XFile file, {
    CompressEvidencePhoto compress = compressEvidencePhoto,
  }) async {
    final bytes = await compress(file);
    final uploaded = await repository.uploadPhoto(
      issueId: issueId,
      bytes: bytes,
    );
    return uploaded.id;
  }

  static Future<void> deletePhoto(
    IssueRepository repository,
    String issueId,
    String photoId,
  ) => repository.deletePhoto(issueId: issueId, photoId: photoId);

  static Future<void> publishDraft(
    IssueRepository repository,
    String issueId,
  ) => repository.publishDraft(issueId);

  static Future<void> deleteDraft(IssueRepository repository, String issueId) =>
      repository.deleteDraft(issueId);

  static Future<List<LoadedIssueDraft>> listDrafts(
    IssueRepository repository,
  ) async {
    final drafts = await repository.listDrafts();
    return [
      for (final issue in drafts)
        (
          issueId: issue.id,
          draft: (
            propertyId: null,
            unitId: issue.unitId,
            category: issue.category.isEmpty ? null : issue.category,
            urgency: toFrontendUrgency(issue.urgency),
            description: issue.description,
            photos: const [],
          ),
          remotePhotos: [
            for (final photo in issue.photos)
              (
                id: photo.id,
                storagePath: photo.storagePath,
                signedUrl: photo.signedUrl,
              ),
          ],
        ),
    ];
  }
}

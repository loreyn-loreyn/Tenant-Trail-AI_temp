import 'package:image_picker/image_picker.dart';

enum IssueUrgencyChoice { low, mid, high }

typedef RepairIssueDraft = ({
  String? propertyId,
  String? unitId,
  String? category,
  IssueUrgencyChoice? urgency,
  String description,
  List<XFile> photos,
});

typedef SaveIssueDraft = Future<String> Function(
  RepairIssueDraft draft, {
  String? issueId,
});

typedef UploadIssuePhoto = Future<void> Function(String issueId, XFile photo);

typedef UploadTrackedIssuePhoto = Future<String> Function(
  String issueId,
  XFile photo,
);

typedef DeleteIssuePhoto = Future<void> Function(
  String issueId,
  String photoId,
);

typedef PublishIssueDraft = Future<void> Function(String issueId);

typedef DeleteIssueDraft = Future<void> Function(String issueId);

typedef RestoredDraftPhoto = ({
  String id,
  String storagePath,
  String? signedUrl,
});

typedef LoadedIssueDraft = ({
  String issueId,
  RepairIssueDraft draft,
  List<RestoredDraftPhoto> remotePhotos,
});

class RepairIssue {
  RepairIssue({
    required this.propertyId,
    required this.unitId,
    required this.category,
    required this.urgency,
    required this.description,
    required List<XFile> photos,
    required this.postedAt,
  }) : photos = List.unmodifiable(photos);

  final String propertyId;
  final String unitId;
  final String category;
  final IssueUrgencyChoice urgency;
  final String description;
  final List<XFile> photos;
  final DateTime postedAt;
}

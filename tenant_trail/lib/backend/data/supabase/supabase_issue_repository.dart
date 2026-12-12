import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/enums.dart';
import '../../models/issue.dart';
import '../../models/issue_photo.dart';
import '../../repositories/issue_repository.dart';

class SupabaseIssueRepository implements IssueRepository {
  SupabaseIssueRepository(this._client);

  static const _issuesSelect =
      '*, units(unit_number), profiles:reported_by(full_name, avatar_url), issue_photos(*)';
  static const _bucket = IssuePhoto.bucketName;

  final SupabaseClient _client;
  final Random _random = Random.secure();

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      throw const IssueAccessDeniedException(
        'You must be signed in to manage issues.',
      );
    }
    return userId;
  }

  String _generateUuidV4() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')]
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  String _toObjectPath(String storagePath) {
    const prefix = '$_bucket/';
    return storagePath.startsWith(prefix)
        ? storagePath.substring(prefix.length)
        : storagePath;
  }

  Future<Map<String, String>> _signObjectPaths(List<String> paths) async {
    if (paths.isEmpty) return const {};
    final signedResults = await _client.storage
        .from(_bucket)
        .createSignedUrlsResult(paths, 3600);
    return {
      for (final item in signedResults)
        if (item case SignedUrlSuccess(:final path, :final signedUrl))
          path: signedUrl,
    };
  }

  Future<List<Issue>> _attachSignedUrls(List<Issue> issues) async {
    final paths = <String>{
      for (final issue in issues)
        for (final photo in issue.photos) photo.bucketObjectPath,
    }.toList();
    if (paths.isEmpty) return issues;

    final signedByPath = await _signObjectPaths(paths);

    return [
      for (final issue in issues)
        issue.photos.isEmpty
            ? issue
            : issue.copyWith(
                photos: [
                  for (final photo in issue.photos)
                    photo.copyWith(
                      signedUrl: signedByPath[photo.bucketObjectPath],
                    ),
                ],
              ),
    ];
  }

  @override
  Future<String?> getTenantUnitId() async {
    final userId = _requireUserId();
    try {
      final row = await _client
          .from('unit_members')
          .select('unit_id')
          .eq('tenant_id', userId)
          .eq('status', 'active')
          .limit(1)
          .maybeSingle();
      return row?['unit_id'] as String?;
    } on PostgrestException catch (error) {
      throw IssueRepositoryException(error.message);
    }
  }

  @override
  Future<Issue> saveDraft(IssueDraftInput input) async {
    final userId = _requireUserId();
    if (input.unitId.trim().isEmpty) {
      throw const IssueValidationException(
        'Select a property or unit before saving a draft.',
      );
    }

    final payload = <String, dynamic>{
      'unit_id': input.unitId,
      'title': input.title.trim(),
      'category': input.category.trim(),
      'urgency': input.urgency.dbValue,
      'description': input.description.trim(),
      'is_draft': true,
    };

    try {
      final existingId = input.issueId;
      final Map<String, dynamic> row;
      if (existingId != null) {
        final updated = await _client
            .from('issues')
            .update(payload)
            .eq('id', existingId)
            .eq('reported_by', userId)
            .eq('is_draft', true)
            .select(_issuesSelect)
            .maybeSingle();
        if (updated == null) {
          throw const IssueAccessDeniedException(
            'Draft not found or you do not have permission to edit it.',
          );
        }
        row = updated;
      } else {
        row = await _client
            .from('issues')
            .insert({
              ...payload,
              'reported_by': userId,
              'status': IssueStatus.reported.dbValue,
            })
            .select(_issuesSelect)
            .single();
      }
      final enriched = await _attachSignedUrls([Issue.fromJson(row)]);
      return enriched.single;
    } on IssueRepositoryException {
      rethrow;
    } on PostgrestException catch (error) {
      throw IssueRepositoryException(error.message);
    } on StorageException catch (error) {
      throw IssueRepositoryException(error.message);
    }
  }

  @override
  Future<List<Issue>> listDrafts() async {
    final userId = _requireUserId();
    try {
      final rows = await _client
          .from('issues')
          .select(_issuesSelect)
          .eq('reported_by', userId)
          .eq('is_draft', true)
          .order('updated_at', ascending: false);

      return await _attachSignedUrls([
        for (final row in rows) Issue.fromJson(row),
      ]);
    } on PostgrestException catch (error) {
      throw IssueRepositoryException(error.message);
    } on StorageException catch (error) {
      throw IssueRepositoryException(error.message);
    }
  }

  @override
  Future<Issue> publishDraft(String issueId) async {
    final userId = _requireUserId();
    try {
      final existingRow = await _client
          .from('issues')
          .select('id, reported_by, is_draft, title, category, description')
          .eq('id', issueId)
          .maybeSingle();
      if (existingRow == null) {
        throw const IssueNotFoundException('Draft not found.');
      }
      if (existingRow['is_draft'] != true) {
        throw const IssueValidationException(
          'Issue has already been published.',
        );
      }
      if (existingRow['reported_by'] != userId) {
        throw const IssueAccessDeniedException(
          'Only the draft author can publish this draft.',
        );
      }

      final title = (existingRow['title'] as String? ?? '').trim();
      final category = (existingRow['category'] as String? ?? '').trim();
      final description = (existingRow['description'] as String? ?? '').trim();
      if (title.isEmpty || category.isEmpty || description.length < 10) {
        throw const IssueValidationException(
          'Complete all required fields before posting.',
        );
      }

      final row = await _client
          .from('issues')
          .update({'is_draft': false})
          .eq('id', issueId)
          .eq('reported_by', userId)
          .eq('is_draft', true)
          .select(_issuesSelect)
          .single();

      final enriched = await _attachSignedUrls([Issue.fromJson(row)]);
      return enriched.single;
    } on IssueRepositoryException {
      rethrow;
    } on PostgrestException catch (error) {
      throw IssueRepositoryException(error.message);
    } on StorageException catch (error) {
      throw IssueRepositoryException(error.message);
    }
  }

  @override
  Future<void> deleteDraft(String issueId) async {
    final userId = _requireUserId();
    try {
      final draftRow = await _client
          .from('issues')
          .select('id, reported_by, is_draft, issue_photos(storage_path)')
          .eq('id', issueId)
          .maybeSingle();

      if (draftRow == null) {
        throw const IssueNotFoundException('Draft not found.');
      }
      if (draftRow['is_draft'] != true || draftRow['reported_by'] != userId) {
        throw const IssueAccessDeniedException(
          'Only your own unpublished drafts can be deleted.',
        );
      }

      final rawPhotos = draftRow['issue_photos'] as List<dynamic>? ?? const [];
      final objectPaths = [
        for (final item in rawPhotos)
          _toObjectPath(
            (item as Map<String, dynamic>)['storage_path'] as String,
          ),
      ];

      if (objectPaths.isNotEmpty) {
        await _client.storage.from(_bucket).remove(objectPaths);
      }

      await _client
          .from('issues')
          .delete()
          .eq('id', issueId)
          .eq('reported_by', userId)
          .eq('is_draft', true);
    } on IssueRepositoryException {
      rethrow;
    } on StorageException catch (error) {
      throw IssueRepositoryException(error.message);
    } on PostgrestException catch (error) {
      throw IssueRepositoryException(error.message);
    }
  }

  @override
  Future<IssuePhoto> uploadPhoto({
    required String issueId,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    if (bytes.isEmpty) {
      throw const IssueValidationException('Cannot upload an empty photo.');
    }
    final userId = _requireUserId();
    final photoId = _generateUuidV4();
    final objectPath = IssuePhoto.buildObjectPath(
      issueId: issueId,
      photoId: photoId,
    );
    final storagePath = IssuePhoto.buildStoragePath(
      issueId: issueId,
      photoId: photoId,
    );

    try {
      await _client.storage
          .from(_bucket)
          .uploadBinary(
            objectPath,
            bytes,
            fileOptions: FileOptions(contentType: contentType, upsert: false),
          );
    } on StorageException catch (error) {
      throw IssueRepositoryException(error.message);
    }

    try {
      final row = await _client
          .from('issue_photos')
          .insert({
            'id': photoId,
            'issue_id': issueId,
            'storage_path': storagePath,
            'uploaded_by': userId,
          })
          .select()
          .single();

      final photo = IssuePhoto.fromJson(row);
      String? signedUrl;
      try {
        signedUrl = await _client.storage
            .from(_bucket)
            .createSignedUrl(objectPath, 3600);
      } on StorageException {
        signedUrl = null;
      }
      return photo.copyWith(signedUrl: signedUrl);
    } on PostgrestException catch (error) {
      await _bestEffortRemoveObject(objectPath);
      throw IssueRepositoryException(error.message);
    }
  }

  Future<void> _bestEffortRemoveObject(String objectPath) async {
    try {
      await _client.storage.from(_bucket).remove([objectPath]);
    } catch (_) {}
  }

  @override
  Future<void> deletePhoto({
    required String issueId,
    required String photoId,
  }) async {
    final userId = _requireUserId();
    try {
      final photoRow = await _client
          .from('issue_photos')
          .select('id, storage_path, issues!inner(reported_by, is_draft)')
          .eq('id', photoId)
          .eq('issue_id', issueId)
          .maybeSingle();

      if (photoRow == null) {
        throw const IssueNotFoundException('Photo not found.');
      }

      final issue = photoRow['issues'] as Map<String, dynamic>?;
      if (issue == null ||
          issue['is_draft'] != true ||
          issue['reported_by'] != userId) {
        throw const IssueAccessDeniedException(
          'Photos can only be removed from your own unpublished drafts.',
        );
      }

      final objectPath = _toObjectPath(photoRow['storage_path'] as String);
      await _client.storage.from(_bucket).remove([objectPath]);

      await _client
          .from('issue_photos')
          .delete()
          .eq('id', photoId)
          .eq('issue_id', issueId);
    } on IssueRepositoryException {
      rethrow;
    } on PostgrestException catch (error) {
      throw IssueRepositoryException(error.message);
    } on StorageException catch (error) {
      throw IssueRepositoryException(error.message);
    }
  }

  @override
  Future<String> getSignedPhotoUrl(
    String storagePath, {
    Duration expiresIn = const Duration(hours: 1),
  }) async {
    _requireUserId();
    try {
      return await _client.storage
          .from(_bucket)
          .createSignedUrl(_toObjectPath(storagePath), expiresIn.inSeconds);
    } on StorageException catch (error) {
      throw IssueRepositoryException(error.message);
    }
  }

  @override
  Future<List<IssuePhoto>> listIssuePhotos(
    String issueId, {
    bool withSignedUrls = true,
  }) async {
    _requireUserId();
    try {
      final rows = await _client
          .from('issue_photos')
          .select()
          .eq('issue_id', issueId)
          .order('created_at', ascending: true);

      final photos = [for (final row in rows) IssuePhoto.fromJson(row)];
      if (!withSignedUrls || photos.isEmpty) return photos;

      final signedByPath = await _signObjectPaths([
        for (final photo in photos) photo.bucketObjectPath,
      ]);
      return [
        for (final photo in photos)
          photo.copyWith(signedUrl: signedByPath[photo.bucketObjectPath]),
      ];
    } on PostgrestException catch (error) {
      throw IssueRepositoryException(error.message);
    } on StorageException catch (error) {
      throw IssueRepositoryException(error.message);
    }
  }

  @override
  Future<List<Issue>> listTimelineIssues({
    IssueStatus? status,
    String? searchQuery,
    int page = 0,
    int pageSize = 20,
  }) async {
    _requireUserId();
    if (page < 0 || pageSize <= 0) return const [];

    try {
      var query = _client
          .from('issues')
          .select(_issuesSelect)
          .eq('is_draft', false);

      if (status != null) {
        query = query.eq('status', status.dbValue);
      }

      final sanitized = (searchQuery ?? '')
          .trim()
          .replaceAll(RegExp(r'[,%()\\]'), ' ')
          .trim();
      if (sanitized.isNotEmpty) {
        query = query.or(
          'title.ilike.%$sanitized%,description.ilike.%$sanitized%',
        );
      }

      final start = page * pageSize;
      final end = start + pageSize - 1;
      final rows = await query
          .order('created_at', ascending: false)
          .range(start, end);

      return await _attachSignedUrls([
        for (final row in rows) Issue.fromJson(row),
      ]);
    } on PostgrestException catch (error) {
      throw IssueRepositoryException(error.message);
    } on StorageException catch (error) {
      throw IssueRepositoryException(error.message);
    }
  }
}

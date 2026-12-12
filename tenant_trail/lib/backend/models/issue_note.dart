import 'enums.dart';

class IssueNote {
  const IssueNote({
    required this.id,
    required this.issueId,
    required this.authorId,
    required this.body,
    required this.createdAt,
    this.authorName,
    this.authorRole,
  });

  final String id;
  final String issueId;
  final String authorId;
  final String body;
  final DateTime createdAt;

  final String? authorName;
  final UserRole? authorRole;

  bool get byLandlord => authorRole == UserRole.landlord;

  factory IssueNote.fromJson(Map<String, dynamic> json) {
    final author = json['profiles'] as Map<String, dynamic>?;
    return IssueNote(
      id: json['id'] as String,
      issueId: json['issue_id'] as String,
      authorId: json['author_id'] as String,
      body: (json['body'] as String?) ?? '',
      createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
      authorName:
          (json['author_name'] as String?) ?? (author?['full_name'] as String?),
      authorRole: UserRole.tryFromDb(
        (json['author_role'] as String?) ?? (author?['role'] as String?),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'issue_id': issueId,
    'author_id': authorId,
    'body': body,
    'created_at': createdAt.toUtc().toIso8601String(),
  };

  IssueNote copyWith({
    String? id,
    String? issueId,
    String? authorId,
    String? body,
    DateTime? createdAt,
    String? authorName,
    UserRole? authorRole,
  }) => IssueNote(
    id: id ?? this.id,
    issueId: issueId ?? this.issueId,
    authorId: authorId ?? this.authorId,
    body: body ?? this.body,
    createdAt: createdAt ?? this.createdAt,
    authorName: authorName ?? this.authorName,
    authorRole: authorRole ?? this.authorRole,
  );
}

import 'enums.dart';

class IssueEvent {
  const IssueEvent({
    required this.id,
    required this.issueId,
    required this.type,
    required this.createdAt,
    this.actorId,
    this.message,
    this.actorName,
    this.actorRole,
  });

  final String id;
  final String issueId;
  final IssueEventType type;
  final DateTime createdAt;
  final String? actorId;
  final String? message;

  final String? actorName;
  final UserRole? actorRole;

  factory IssueEvent.fromJson(Map<String, dynamic> json) {
    final actor = json['profiles'] as Map<String, dynamic>?;
    return IssueEvent(
      id: json['id'] as String,
      issueId: json['issue_id'] as String,
      type: IssueEventType.fromDb(json['type'] as String),
      createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
      actorId: json['actor_id'] as String?,
      message: json['message'] as String?,
      actorName:
          (json['actor_name'] as String?) ?? (actor?['full_name'] as String?),
      actorRole: UserRole.tryFromDb(
        (json['actor_role'] as String?) ?? (actor?['role'] as String?),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'issue_id': issueId,
    'type': type.dbValue,
    'actor_id': actorId,
    'message': message,
    'created_at': createdAt.toUtc().toIso8601String(),
  };

  IssueEvent copyWith({
    String? id,
    String? issueId,
    IssueEventType? type,
    DateTime? createdAt,
    String? actorId,
    String? message,
    String? actorName,
    UserRole? actorRole,
  }) => IssueEvent(
    id: id ?? this.id,
    issueId: issueId ?? this.issueId,
    type: type ?? this.type,
    createdAt: createdAt ?? this.createdAt,
    actorId: actorId ?? this.actorId,
    message: message ?? this.message,
    actorName: actorName ?? this.actorName,
    actorRole: actorRole ?? this.actorRole,
  );
}

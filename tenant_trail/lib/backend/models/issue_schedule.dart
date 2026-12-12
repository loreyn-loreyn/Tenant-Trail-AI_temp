import 'enums.dart';

class IssueSchedule {
  const IssueSchedule({
    required this.id,
    required this.issueId,
    required this.proposedBy,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.updatedAt,
  });

  final String id;
  final String issueId;
  final String proposedBy;
  final DateTime startsAt;
  final DateTime endsAt;
  final ScheduleStatus status;
  final DateTime updatedAt;

  bool get awaitingResponse => status == ScheduleStatus.proposed;

  factory IssueSchedule.fromJson(Map<String, dynamic> json) => IssueSchedule(
    id: json['id'] as String,
    issueId: json['issue_id'] as String,
    proposedBy: json['proposed_by'] as String,
    startsAt: DateTime.parse(json['starts_at'] as String).toUtc(),
    endsAt: DateTime.parse(json['ends_at'] as String).toUtc(),
    status: ScheduleStatus.fromDb(json['status'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String).toUtc(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'issue_id': issueId,
    'proposed_by': proposedBy,
    'starts_at': startsAt.toUtc().toIso8601String(),
    'ends_at': endsAt.toUtc().toIso8601String(),
    'status': status.dbValue,
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };

  IssueSchedule copyWith({
    String? id,
    String? issueId,
    String? proposedBy,
    DateTime? startsAt,
    DateTime? endsAt,
    ScheduleStatus? status,
    DateTime? updatedAt,
  }) => IssueSchedule(
    id: id ?? this.id,
    issueId: issueId ?? this.issueId,
    proposedBy: proposedBy ?? this.proposedBy,
    startsAt: startsAt ?? this.startsAt,
    endsAt: endsAt ?? this.endsAt,
    status: status ?? this.status,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

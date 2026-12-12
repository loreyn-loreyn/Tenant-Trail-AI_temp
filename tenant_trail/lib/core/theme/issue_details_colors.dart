import 'package:material_ui/material_ui.dart';

import '../../backend/models/enums.dart';

class DetailColors {
  // Brand Primary (Deep Forest)
  static const primary = Color(0xFF1F5634);
  static const primaryDark = Color(0xFF153E25);
  static const primarySoft = Color(0xFFEAF3EC);
  static const primaryBorder = Color(0xFFC5DCCB);

  // Surfaces & Canvas
  static const background = Color(0xFFF6F5F0);
  static const card = Color(0xFFFFFFFF);
  static const surfaceVariant = Color(0xFFEEECE4);
  static const line = Color(0xFFE2DFD5);
  static const scheduleBg = Color(0xFFEAF3EC);

  // Ink Hierarchy
  static const neutral = Color(0xFF18221C);
  static const secondary = Color(0xFF4E5D53);
  static const tertiary = Color(0xFF7A877F);

  // Semantic Status
  static const reported = Color(0xFFC83E3B);
  static const reportedBg = Color(0xFFFDF0EF);

  static const acknowledged = Color(0xFFB87A00);
  static const acknowledgedBg = Color(0xFFFDF6E3);

  static const scheduled = Color(0xFF255FD1);
  static const scheduledBg = Color(0xFFEEF4FF);

  static const inProgress = Color(0xFFC0561B);
  static const inProgressBg = Color(0xFFFDF1E8);

  static const resolved = Color(0xFF1F5634);
  static const resolvedBg = Color(0xFFEAF3EC);

  static const declined = Color(0xFF66726A);
  static const declinedBg = Color(0xFFF0F2F0);

  // Urgency
  static const low = Color(0xFF5E6B62);
  static const lowBg = Color(0xFFF0F2F0);

  static const mid = Color(0xFFB87A00);
  static const midBg = Color(0xFFFDF6E3);

  static const high = Color(0xFFC83E3B);
  static const highBg = Color(0xFFFDF0EF);
}

extension DetailStatusColors on IssueStatus {
  Color get detailColor => switch (this) {
    IssueStatus.reported => DetailColors.reported,
    IssueStatus.acknowledged => DetailColors.acknowledged,
    IssueStatus.scheduled => DetailColors.scheduled,
    IssueStatus.inProgress => DetailColors.inProgress,
    IssueStatus.resolved => DetailColors.resolved,
    IssueStatus.declined => DetailColors.declined,
  };

  Color get detailBgColor => switch (this) {
    IssueStatus.reported => DetailColors.reportedBg,
    IssueStatus.acknowledged => DetailColors.acknowledgedBg,
    IssueStatus.scheduled => DetailColors.scheduledBg,
    IssueStatus.inProgress => DetailColors.inProgressBg,
    IssueStatus.resolved => DetailColors.resolvedBg,
    IssueStatus.declined => DetailColors.declinedBg,
  };
}

extension DetailUrgencyColors on Urgency {
  Color get detailColor => switch (this) {
    Urgency.low => DetailColors.low,
    Urgency.mid => DetailColors.mid,
    Urgency.high => DetailColors.high,
  };

  Color get detailBgColor => switch (this) {
    Urgency.low => DetailColors.lowBg,
    Urgency.mid => DetailColors.midBg,
    Urgency.high => DetailColors.highBg,
  };
}

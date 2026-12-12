import 'package:material_ui/material_ui.dart';

import '../../../backend/models/enums.dart';
import '../../../backend/models/issue.dart';
import '../../../core/theme/timeline_colors.dart';
import '../../../core/theme/timeline_styles.dart';
import '../models/timeline_role.dart';
import '../utils/timeline_format.dart';
import 'priority_chip.dart';
import 'status_chip.dart';

class TimelineItem extends StatelessWidget {
  const TimelineItem({
    super.key,
    required this.issue,
    required this.role,
    required this.isLast,
    this.onTap,
  });

  final Issue issue;
  final TimelineRole role;
  final bool isLast;
  final VoidCallback? onTap;

  String _categoryName(String title) {
    final idx = title.indexOf(':');
    return idx > 0 && idx < 24 ? title.substring(0, idx).trim() : '';
  }

  String _cleanTitle(String title) {
    final idx = title.indexOf(':');
    if (idx > 0 && idx < 24) {
      final rest = title.substring(idx + 1).trim();
      if (rest.isNotEmpty) return rest;
    }
    return title;
  }

  @override
  Widget build(BuildContext context) {
    final done = issue.status == IssueStatus.resolved;
    final isLandlord = role == TimelineRole.landlord;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: isLandlord ? 46 : 24,
            child: Column(
              children: [
                SizedBox(height: isLandlord ? 8 : 18),
                if (isLandlord)
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.10),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const CircleAvatar(
                      radius: 20,
                      backgroundColor: TimelineColors.primarySoft,
                      backgroundImage: AssetImage('assets/branding/avatar.jpg'),
                    ),
                  )
                else
                  Container(
                    width: done ? 18 : 13,
                    height: done ? 18 : 13,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done
                          ? TimelineColors.resolved
                          : TimelineColors.card,
                      border: Border.all(
                        color: issue.status.color,
                        width: done ? 0 : 3,
                      ),
                    ),
                    child: done
                        ? const Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: Colors.white,
                          )
                        : null,
                  ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2.5,
                      margin: const EdgeInsets.only(top: 4),
                      color: const Color(0xFFC5C0B4),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _card(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card() {
    final category = _categoryName(issue.title);
    final cleanTitle = _cleanTitle(issue.title);
    final unit = issue.unitNumber;
    final eyebrow = [
      if (category.isNotEmpty) category,
      if (unit != null && unit.isNotEmpty) unit,
    ].join(' · ');

    return Container(
      decoration: BoxDecoration(
        color: TimelineColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TimelineColors.line, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 4, color: issue.status.color),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(15, 14, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  eyebrow.isEmpty
                                      ? timeAgo(issue.createdAt)
                                      : eyebrow,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: TimelineColors.secondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusChip(issue.status),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            cleanTitle,
                            style: const TextStyle(
                              fontSize: 19,
                              height: 1.25,
                              letterSpacing: -0.25,
                              fontWeight: FontWeight.w700,
                              color: TimelineColors.neutral,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              PriorityChip(issue.urgency),
                              const Spacer(),
                              Text(
                                timeAgo(issue.createdAt),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: TimelineColors.tertiary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: TimelineColors.tertiary,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

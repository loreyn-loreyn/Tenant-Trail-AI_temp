import 'package:material_ui/material_ui.dart';

import '../../../backend/models/enums.dart';
import '../../../backend/models/issue_schedule.dart';
import '../../../core/theme/issue_details_colors.dart';
import '../utils/detail_format.dart';

class ScheduleCard extends StatelessWidget {
  const ScheduleCard({
    super.key,
    required this.schedule,
    required this.statusText,
    required this.canRespond,
    required this.onConfirm,
    required this.onReschedule,
    this.busy = false,
  });

  final IssueSchedule schedule;
  final String statusText;
  final bool canRespond;
  final VoidCallback onConfirm;
  final VoidCallback onReschedule;
  final bool busy;

  static const _months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  @override
  Widget build(BuildContext context) {
    final local = schedule.startsAt.toLocal();
    final month = _months[local.month - 1];
    final day = '${local.day}';
    final timeRange =
        '${fmtTime(schedule.startsAt)} – ${fmtTime(schedule.endsAt)}';
    final isConfirmed = schedule.status == ScheduleStatus.confirmed;

    final accent = isConfirmed ? DetailColors.primary : DetailColors.scheduled;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isConfirmed
            ? DetailColors.primarySoft
            : DetailColors.surfaceVariant,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isConfirmed
              ? DetailColors.primary.withValues(alpha: 0.22)
              : DetailColors.line,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 60,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: DetailColors.card,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      color: accent,
                      alignment: Alignment.center,
                      child: Text(
                        month,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          day,
                          style: const TextStyle(
                            fontSize: 20,
                            height: 1.0,
                            fontWeight: FontWeight.w800,
                            color: DetailColors.neutral,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'REPAIR VISIT',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timeRange,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: DetailColors.neutral,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (isConfirmed) ...[
                          Icon(
                            Icons.check_circle_rounded,
                            size: 14,
                            color: accent,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            statusText,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.32,
                              color: DetailColors.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (canRespond) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: busy ? null : onConfirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: DetailColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Confirm visit'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextButton(
                    onPressed: busy ? null : onReschedule,
                    style: TextButton.styleFrom(
                      foregroundColor: DetailColors.neutral,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Ask another time'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

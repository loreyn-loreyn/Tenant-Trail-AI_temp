import 'package:material_ui/material_ui.dart';

import '../models/trail_step.dart';
import '../../../core/theme/issue_details_colors.dart';

class StatusTrail extends StatelessWidget {
  const StatusTrail({super.key, required this.steps});

  final List<TrailStep> steps;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          _TrailRow(step: steps[i], isLast: i == steps.length - 1),
      ],
    );
  }
}

class _TrailRow extends StatelessWidget {
  const _TrailRow({required this.step, required this.isLast});

  final TrailStep step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final pending = step.state == TrailState.pending;
    final current = step.state == TrailState.current;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                _node(),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: step.state == TrailState.done
                          ? DetailColors.primary.withValues(alpha: 0.35)
                          : DetailColors.line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          step.title,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            color: current
                                ? DetailColors.primary
                                : (pending
                                      ? DetailColors.tertiary
                                      : DetailColors.neutral),
                          ),
                        ),
                      ),
                      if (step.badge != null) ...[
                        const SizedBox(width: 8),
                        _Badge(step.badge!),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    step.subtitle,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: DetailColors.secondary,
                    ),
                  ),
                  if (step.note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        step.note!,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: DetailColors.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _node() {
    switch (step.state) {
      case TrailState.done:
        return Container(
          width: 26,
          height: 26,
          decoration: const BoxDecoration(
            color: DetailColors.resolved,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
        );
      case TrailState.current:
        return Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: DetailColors.resolved, width: 2.5),
          ),
          child: Center(
            child: Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(
                color: DetailColors.resolved,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      case TrailState.pending:
        return Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: DetailColors.line, width: 2),
          ),
          child: Center(
            child: Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(
                color: DetailColors.line,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
    }
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: DetailColors.primary.withAlpha(30),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.edit_outlined,
            size: 10,
            color: DetailColors.primary,
          ),
          const SizedBox(width: 3),
          Text(
            text,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: DetailColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

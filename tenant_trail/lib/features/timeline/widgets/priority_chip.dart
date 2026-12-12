import 'package:material_ui/material_ui.dart';

import '../../../backend/models/enums.dart';
import '../../../core/theme/timeline_styles.dart';

class PriorityChip extends StatelessWidget {
  const PriorityChip(this.priority, {super.key});
  final Urgency priority;

  @override
  Widget build(BuildContext context) {
    final color = priority.color;
    final (icon, iconSize) = switch (priority) {
      Urgency.high => (Icons.priority_high_rounded, 15.0),
      Urgency.mid => (Icons.drag_handle_rounded, 16.0),
      Urgency.low => (Icons.keyboard_double_arrow_down_rounded, 16.0),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: iconSize, color: color),
        const SizedBox(width: 4),
        Text(
          '${priority.label} priority',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

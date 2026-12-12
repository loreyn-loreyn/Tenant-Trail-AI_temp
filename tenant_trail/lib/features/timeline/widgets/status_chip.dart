import 'package:material_ui/material_ui.dart';

import '../../../backend/models/enums.dart';
import '../../../core/theme/timeline_styles.dart';

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final IssueStatus status;

  @override
  Widget build(BuildContext context) {
    final color = status.color;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          status.label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

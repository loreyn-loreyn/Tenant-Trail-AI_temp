import 'package:material_ui/material_ui.dart';

import '../../../backend/models/enums.dart';
import '../../../core/theme/timeline_colors.dart';

class StatusFilterButton extends StatelessWidget {
  const StatusFilterButton({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final IssueStatus? selected;
  final ValueChanged<IssueStatus?> onChanged;

  static const _all = -1;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      tooltip: 'Filter by status',
      icon: Icon(
        Icons.filter_list_rounded,
        color: selected == null
            ? TimelineColors.tertiary
            : TimelineColors.primary,
      ),
      onSelected: (value) =>
          onChanged(value == _all ? null : IssueStatus.values[value]),
      itemBuilder: (_) => [
        CheckedPopupMenuItem<int>(
          value: _all,
          checked: selected == null,
          child: const Text('All'),
        ),
        for (final status in IssueStatus.values)
          CheckedPopupMenuItem<int>(
            value: status.index,
            checked: selected == status,
            child: Text(status.label),
          ),
      ],
    );
  }
}

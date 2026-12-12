import 'package:material_ui/material_ui.dart';

import '../../../backend/models/enums.dart';

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key, this.onPhoto = false});

  final IssueStatus status;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, dot) = _palette(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
        boxShadow: onPhoto
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            status.label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  static (Color bg, Color fg, Color dot) _palette(IssueStatus s) => switch (s) {
    IssueStatus.reported => (
      const Color(0xFFF6F5F0),
      const Color(0xFF18221C),
      const Color(0xFFB84A27),
    ),
    IssueStatus.acknowledged => (
      const Color(0xFFF6F5F0),
      const Color(0xFF18221C),
      const Color(0xFFB87A00),
    ),
    IssueStatus.scheduled => (
      const Color(0xFFF6F5F0),
      const Color(0xFF18221C),
      const Color(0xFF1F6E7A),
    ),
    IssueStatus.inProgress => (
      const Color(0xFFF6F5F0),
      const Color(0xFF18221C),
      const Color(0xFFC0561B),
    ),
    IssueStatus.resolved => (
      const Color(0xFFF6F5F0),
      const Color(0xFF18221C),
      const Color(0xFF1F5634),
    ),
    IssueStatus.declined => (
      const Color(0xFFF6F5F0),
      const Color(0xFF4E5D53),
      const Color(0xFF7A877F),
    ),
  };
}

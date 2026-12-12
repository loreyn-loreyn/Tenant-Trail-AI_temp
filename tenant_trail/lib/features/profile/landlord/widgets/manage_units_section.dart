import 'package:material_ui/material_ui.dart';

enum UnitStatus { active, pending }

class ManagedUnit {
  final String id;
  final String unitAndProperty;
  final String tenantLabel;
  final UnitStatus status;

  const ManagedUnit({
    required this.id,
    required this.unitAndProperty,
    required this.tenantLabel,
    required this.status,
  });

  ManagedUnit copyWith({
    String? unitAndProperty,
    String? tenantLabel,
    UnitStatus? status,
  }) {
    return ManagedUnit(
      id: id,
      unitAndProperty: unitAndProperty ?? this.unitAndProperty,
      tenantLabel: tenantLabel ?? this.tenantLabel,
      status: status ?? this.status,
    );
  }
}

class ManageUnitsSection extends StatelessWidget {
  final List<ManagedUnit> units;
  final ValueChanged<ManagedUnit> onEditUnit;
  final ValueChanged<ManagedUnit> onRemoveUnit;
  final ValueChanged<ManagedUnit> onResendAction;

  const ManageUnitsSection({
    super.key,
    required this.units,
    required this.onEditUnit,
    required this.onRemoveUnit,
    required this.onResendAction,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Manage Units',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: Color(0xFF18221C),
              ),
            ),
            Text(
              '${units.length} ${units.length == 1 ? 'unit' : 'units'}',
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4E5D53),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ListView.separated(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: units.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            final unit = units[index];
            return _UnitCard(
              unit: unit,
              onEdit: () => onEditUnit(unit),
              onRemove: () => onRemoveUnit(unit),
              onResend: unit.status == UnitStatus.pending
                  ? () => onResendAction(unit)
                  : null,
            );
          },
        ),
      ],
    );
  }
}

class _UnitCard extends StatelessWidget {
  final ManagedUnit unit;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback? onResend;

  const _UnitCard({
    required this.unit,
    required this.onEdit,
    required this.onRemove,
    required this.onResend,
  });

  static const Color _forestDark = Color(0xFF163B26);
  static const Color _forestMid = Color(0xFF1F5634);
  static const Color _pendingOchre = Color(0xFFB87A00);
  static const Color _ink = Color(0xFF18221C);
  static const Color _secondary = Color(0xFF4E5D53);
  static const Color _line = Color(0xFFE2DFD5);
  static const Color _paper = Color(0xFFF6F5F0);

  @override
  Widget build(BuildContext context) {
    final isPending = unit.status == UnitStatus.pending;
    final accent = isPending ? _pendingOchre : _forestMid;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              unit.unitAndProperty,
                              style: const TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                                color: _ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isPending ? 'Pending' : 'Active',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        unit.tenantLabel,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: _secondary,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: _line),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: _ActionPill(
                              icon: Icons.edit_outlined,
                              label: 'Edit',
                              onTap: onEdit,
                              background: _paper,
                              foreground: _ink,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ActionPill(
                              icon: Icons.person_remove_outlined,
                              label: 'Remove',
                              onTap: onRemove,
                              background: _paper,
                              foreground: const Color(0xFFC83E3B),
                            ),
                          ),
                          if (onResend != null) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: _ActionPill(
                                icon: Icons.send_rounded,
                                label: 'Resend Invite',
                                onTap: onResend!,
                                background: _forestDark,
                                foreground: Colors.white,
                              ),
                            ),
                          ],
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
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

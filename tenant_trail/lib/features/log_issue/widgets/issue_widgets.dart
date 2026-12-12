import 'package:material_ui/material_ui.dart';

const issueBackground = Color(0xFFF6F5F0);
const issueGreen = Color(0xFF1F5634);
const issueHeroDark = Color(0xFF163B26);
const issueHeroMid = Color(0xFF23593A);
const issueSage = Color(0xFFEAF3EC);
const issueText = Color(0xFF18221C);
const issueMuted = Color(0xFF66726A);
const issueBorder = Color(0xFFE2DFD5);
const maintenanceFieldBorder = Color(0xFFE2DFD5);
const issueError = Color(0xFFB84A27);
const issueErrorBackground = Color(0xFFFDF0EC);

ButtonStyle maintenanceSelectorStyle({required bool showError}) =>
    OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: issueText,
      side: BorderSide(
        color: showError ? issueError : maintenanceFieldBorder,
        width: showError ? 1.5 : 1,
      ),
      minimumSize: const Size(0, 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );

const issueLabelStyle = TextStyle(
  color: issueText,
  fontSize: 17,
  fontWeight: FontWeight.w700,
);

class IssueLabel extends StatelessWidget {
  const IssueLabel(
    this.label, {
    super.key,
    this.required = false,
    this.compact = false,
  });

  final String label;
  final bool required;
  final bool compact;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: label,
      children: [
        if (required)
          const TextSpan(
            text: ' *',
            semanticsLabel: ' (required)',
            style: TextStyle(color: issueError, fontWeight: FontWeight.bold),
          ),
      ],
    ),
    style: compact ? issueLabelStyle : issueLabelStyle,
  );
}

class IssueNotice extends StatelessWidget {
  const IssueNotice(
    this.message, {
    super.key,
    this.isError = false,
    this.compact = false,
    this.action,
  });

  final String message;
  final bool isError;
  final bool compact;
  final Widget? action;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: isError ? issueErrorBackground : issueSage,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: isError || compact
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            size: isError || compact ? 20 : 22,
            color: isError ? issueError : issueGreen,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: issueText,
                fontSize: compact ? 14.5 : 15,
                height: 1.45,
              ),
            ),
          ),
          if (action case final trailing?) ...[
            const SizedBox(width: 8),
            trailing,
          ],
        ],
      ),
    ),
  );
}

class IssuePhotos extends StatelessWidget {
  const IssuePhotos({
    super.key,
    required this.thumbnails,
    required this.onGallery,
    required this.onCamera,
    required this.onRemove,
    required this.busy,
    this.failedIndices = const {},
    this.uploadedIndices = const {},
  });

  static const maxPhotos = 3;

  final List<Widget> thumbnails;
  final VoidCallback onGallery;
  final VoidCallback onCamera;
  final ValueChanged<int> onRemove;
  final bool busy;
  final Set<int> failedIndices;
  final Set<int> uploadedIndices;

  @override
  Widget build(BuildContext context) {
    final count = thumbnails.length;
    final disabled = count >= maxPhotos || busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            const IssueLabel('Evidence', compact: true),
            const Spacer(),
            Text(
              'Optional | $count of $maxPhotos added',
              style: const TextStyle(color: issueMuted, fontSize: 14.5),
            ),
          ],
        ),
        const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _PhotoAction(
                  icon: Icons.photo_library_outlined,
                  label: 'Upload Image',
                  onPressed: disabled ? null : onGallery,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _PhotoAction(
                  icon: Icons.photo_camera_outlined,
                  label: 'Capture Photo',
                  onPressed: disabled ? null : onCamera,
                ),
              ),
            ],
          ),
        ),
        if (count > 0) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              for (var index = 0; index < maxPhotos; index++) ...[
                if (index != 0) const SizedBox(width: 8),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: index < count
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              color: issueSage,
                              borderRadius: BorderRadius.circular(12),
                              border: failedIndices.contains(index)
                                  ? Border.all(color: issueError, width: 1.5)
                                  : null,
                            ),
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: thumbnails[index],
                                  ),
                                ),
                                if (failedIndices.contains(index))
                                  Positioned(
                                    left: 6,
                                    bottom: 6,
                                    child: Semantics(
                                      label:
                                          'Upload failed for evidence photo ${index + 1}',
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                          color: issueErrorBackground,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.error_outline,
                                          size: 16,
                                          color: issueError,
                                        ),
                                      ),
                                    ),
                                  )
                                else if (uploadedIndices.contains(index))
                                  Positioned(
                                    left: 6,
                                    bottom: 6,
                                    child: Semantics(
                                      label:
                                          'Uploaded evidence photo ${index + 1}',
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                          color: issueSage,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.cloud_done_outlined,
                                          size: 16,
                                          color: issueGreen,
                                        ),
                                      ),
                                    ),
                                  ),
                                Align(
                                  alignment: Alignment.topRight,
                                  child: IconButton(
                                    tooltip:
                                        'Remove evidence photo ${index + 1}',
                                    onPressed: busy
                                        ? null
                                        : () => onRemove(index),
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      disabledBackgroundColor: issueSage,
                                      minimumSize: const Size.square(36),
                                      padding: const EdgeInsets.all(8),
                                    ),
                                    color: issueGreen,
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _PhotoAction extends StatelessWidget {
  const _PhotoAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: const _DashedBorder(),
    child: Material(
      color: issueSage,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: onPressed == null ? issueMuted : issueGreen,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: onPressed == null ? issueMuted : issueGreen,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(11),
        ),
      );
    final paint = Paint()
      ..color = maintenanceFieldBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    for (final metric in path.computeMetrics()) {
      for (var offset = 0.0; offset < metric.length; offset += 8) {
        canvas.drawPath(metric.extractPath(offset, offset + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => false;
}

PreferredSizeWidget buildIssueAppBar(
  BuildContext context,
  VoidCallback? onSaveDraft, {
  bool subtleDraft = false,
}) => AppBar(
  backgroundColor: issueBackground,
  surfaceTintColor: Colors.transparent,
  foregroundColor: issueGreen,
  leadingWidth: 48,
  titleSpacing: ModalRoute.of(context)?.canPop == true ? 4 : 16,
  actionsPadding: const EdgeInsetsDirectional.only(end: 16),
  actions: [
    TextButton(
      onPressed: onSaveDraft,
      style: TextButton.styleFrom(
        backgroundColor: subtleDraft
            ? Colors.transparent
            : const Color(0xFFE9F1E8),
        foregroundColor: issueGreen,
        side: subtleDraft
            ? BorderSide.none
            : const BorderSide(color: Color(0xFFD2E1D2)),
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.4,
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bookmark_border_rounded, size: 18),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Save draft',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    ),
  ],
  title: Row(
    children: [
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: issueGreen,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.build_outlined, size: 20, color: Colors.white),
      ),
      const SizedBox(width: 8),
      const Flexible(
        child: Text(
          'Tenant Trail',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: issueGreen,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  ),
);

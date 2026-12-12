import 'package:material_ui/material_ui.dart';

class AppBottomNav extends StatefulWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    this.onLogIssuePressed,
  });

  final int currentIndex;
  final ValueChanged<int> onTabSelected;

  final VoidCallback? onLogIssuePressed;

  static const Color _barColor = Color(0xFF163B26);

  @override
  State<AppBottomNav> createState() => _AppBottomNavState();
}

class _AppBottomNavState extends State<AppBottomNav>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _posAnim;
  int _prevIndex = 0;

  static const _items = [
    (
      icon: Icons.home_rounded,
      inactiveIcon: Icons.home_outlined,
      label: 'Home',
    ),
    (
      icon: Icons.schedule_rounded,
      inactiveIcon: Icons.schedule_outlined,
      label: 'Timeline',
    ),
    (
      icon: Icons.person_rounded,
      inactiveIcon: Icons.person_outline_rounded,
      label: 'Profile',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _prevIndex = widget.currentIndex;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _posAnim = AlwaysStoppedAnimation(widget.currentIndex.toDouble());
  }

  @override
  void didUpdateWidget(covariant AppBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _prevIndex = oldWidget.currentIndex;
      _animateTo(widget.currentIndex.toDouble());
    }
  }

  void _animateTo(double target) {
    final start = _posAnim.value;
    _posAnim = Tween<double>(
      begin: start,
      end: target,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller
      ..reset()
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const double barHeight = 62;
    const double bubbleSize = 54;
    const double barTopOffset = 20;
    const double totalHeight = barHeight + barTopOffset;
    const double innerInset = 24;

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      child: SizedBox(
        height: totalHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final slotWidth = (width - innerInset * 2) / _items.length;

            return AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final pos = _posAnim.value;
                final centerX = innerInset + slotWidth * (pos + 0.5);
                final t = _controller.value;
                final isAnimating = _controller.isAnimating;
                final bubbleDip = isAnimating
                    ? (1 - (2 * t - 1).abs()) * 10.0
                    : 0.0;
                final bubbleIcon = (!isAnimating || t >= 0.5)
                    ? _items[widget.currentIndex].icon
                    : _items[_prevIndex].icon;

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: barTopOffset,
                      height: barHeight,
                      child: CustomPaint(
                        painter: _CurvedNavPainter(
                          centerX: centerX,
                          color: AppBottomNav._barColor,
                        ),
                      ),
                    ),
                    Positioned(
                      left: centerX - (bubbleSize / 2),
                      top: bubbleDip,
                      child: Container(
                        width: bubbleSize,
                        height: bubbleSize,
                        decoration: BoxDecoration(
                          color: AppBottomNav._barColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppBottomNav._barColor.withValues(
                                alpha: 0.26,
                              ),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(bubbleIcon, color: Colors.white, size: 28),
                      ),
                    ),
                    Positioned(
                      left: innerInset,
                      right: innerInset,
                      top: barTopOffset,
                      height: barHeight,
                      child: Row(
                        children: [
                          for (var i = 0; i < _items.length; i++)
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => widget.onTabSelected(i),
                                child: Semantics(
                                  label: _items[i].label,
                                  selected: i == widget.currentIndex,
                                  child: Center(
                                    child: Opacity(
                                      opacity: i == widget.currentIndex
                                          ? 0.0
                                          : ((pos - i).abs() - 0.35).clamp(
                                                  0.0,
                                                  1.0,
                                                ) *
                                                0.85,
                                      child: Icon(
                                        _items[i].inactiveIcon,
                                        color: Colors.white,
                                        size: 27,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class LogIssueFab extends StatelessWidget {
  const LogIssueFab({super.key, required this.onPressed});

  final VoidCallback onPressed;

  static const Color _accent = Color(0xFFB84A27);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Tooltip(
        message: 'Log Issue',
        child: Material(
          color: _accent,
          elevation: 6,
          shadowColor: _accent.withValues(alpha: 0.35),
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: const SizedBox(
              width: 62,
              height: 62,
              child: Icon(Icons.edit_outlined, color: Colors.white, size: 28),
            ),
          ),
        ),
      ),
    );
  }
}

class _CurvedNavPainter extends CustomPainter {
  const _CurvedNavPainter({required this.centerX, required this.color});

  final double centerX;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const double cornerRadius = 24;
    const double notchHalfWidth = 50;
    const double notchDepth = 43;

    final notchStart = (centerX - notchHalfWidth).clamp(
      cornerRadius,
      size.width - cornerRadius,
    );
    final notchEnd = (centerX + notchHalfWidth).clamp(
      cornerRadius,
      size.width - cornerRadius,
    );
    final leftSpan = centerX - notchStart;
    final rightSpan = notchEnd - centerX;

    final path = Path()
      ..moveTo(0, cornerRadius)
      ..quadraticBezierTo(0, 0, cornerRadius, 0)
      ..lineTo(notchStart, 0)
      ..cubicTo(
        notchStart + leftSpan * 0.36,
        0,
        centerX - leftSpan * 0.62,
        notchDepth,
        centerX,
        notchDepth,
      )
      ..cubicTo(
        centerX + rightSpan * 0.62,
        notchDepth,
        notchEnd - rightSpan * 0.36,
        0,
        notchEnd,
        0,
      )
      ..lineTo(size.width - cornerRadius, 0)
      ..quadraticBezierTo(size.width, 0, size.width, cornerRadius)
      ..lineTo(size.width, size.height - cornerRadius)
      ..quadraticBezierTo(
        size.width,
        size.height,
        size.width - cornerRadius,
        size.height,
      )
      ..lineTo(cornerRadius, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - cornerRadius)
      ..close();

    canvas.drawShadow(path, color.withValues(alpha: 0.22), 10, false);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CurvedNavPainter oldDelegate) =>
      oldDelegate.centerX != centerX || oldDelegate.color != color;
}

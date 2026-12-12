import 'dart:async';

import 'package:material_ui/material_ui.dart';

class AnimatedSplashScreen extends StatefulWidget {
  const AnimatedSplashScreen({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<AnimatedSplashScreen> createState() => _AnimatedSplashScreenState();
}

class _AnimatedSplashScreenState extends State<AnimatedSplashScreen>
    with SingleTickerProviderStateMixin {
  static const Color _backgroundColor = Color(0xFFF6F5F0);
  static const Duration _holdDuration = Duration(milliseconds: 350);
  static const Duration _exitDuration = Duration(milliseconds: 550);

  late final AnimationController _exitController;
  late final Animation<double> _zoomInAnimation;
  late final Animation<double> _fadeOutAnimation;
  Timer? _holdTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _exitController = AnimationController(vsync: this, duration: _exitDuration);

    _zoomInAnimation = Tween<double>(begin: 1.0, end: 5.0).animate(
      CurvedAnimation(parent: _exitController, curve: Curves.easeInCubic),
    );
    _fadeOutAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _exitController,
        curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _exitController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        widget.onComplete();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _beginExitAfterHold();
    }
  }

  Future<void> _beginExitAfterHold() async {
    try {
      await precacheImage(
        const AssetImage('assets/images/app_icon.png'),
        context,
      );
    } catch (_) {}
    if (!mounted) return;
    _holdTimer = Timer(_holdDuration, () {
      if (mounted) {
        _exitController.forward();
      }
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final compact = screenSize.height < 640 || screenSize.width < 340;
    final logoSize = compact ? 136.0 : 164.0;

    return AnimatedBuilder(
      animation: _exitController,
      builder: (context, child) {
        final exitFade = _fadeOutAnimation.value.clamp(0.0, 1.0);
        final zoomScale = _zoomInAnimation.value;
        final isExiting = _exitController.status != AnimationStatus.dismissed;

        return IgnorePointer(
          ignoring: isExiting,
          child: Opacity(
            opacity: exitFade,
            child: ColoredBox(
              color: _backgroundColor,
              child: Center(
                child: Transform.scale(scale: zoomScale, child: child),
              ),
            ),
          ),
        );
      },
      child: Image.asset(
        'assets/images/app_icon.png',
        width: logoSize,
        height: logoSize,
        fit: BoxFit.contain,
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/tenant_trail_branding.dart';
import '../auth/auth_screen.dart';
import 'fluid_edge.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  int currentPage = 0;
  int? _incomingPage;
  Timer? _autoSlideTimer;

  late final Ticker _ticker;
  late final AnimationController _page4EntranceController;
  late final Animation<double> _logoEntrance;
  late final Animation<double> _titleEntrance;
  late final Animation<double> _taglineEntrance;
  late final Animation<double> _buttonEntrance;

  final FluidEdge _fluidEdge = FluidEdge();
  Duration _lastTickElapsed = Duration.zero;
  int _edgeFrameVersion = 0;

  bool _isDragging = false;
  bool _isTransitioning = false;
  double _dragDistance = 0;
  double _dragOriginY = 0.5;

  static const int _featurePageCount = 3;
  static const int _pageCount = _featurePageCount + 1;
  static const Duration _slideDuration = Duration(seconds: 7);
  static const Duration _page4EntranceDuration = Duration(milliseconds: 900);
  static const double _footerReservedHeight = 116;

  static const List<Offset> _pageBackgroundScales = [
    Offset(-1, -1),
    Offset(1, 1),
    Offset(1, -1),
    Offset(1, 1),
  ];

  static const List<Widget> _featurePages = [
    _FeaturePage(
      imageAsset: 'assets/images/PAGE 1 ICON.png',
      heading: 'Your Home, All in One Place',
      description:
          'Keep your rental information organized and easily accessible. '
          'Find your residence details whenever you need them.',
    ),
    _FeaturePage(
      imageAsset: 'assets/images/PAGE 2 ICON.png',
      heading: 'Report Issues, Track Progress',
      description:
          'Need a repair? Report maintenance concerns and follow their '
          'progress from submission to resolution.',
    ),
    _FeaturePage(
      imageAsset: 'assets/images/PAGE 3 ICON.png',
      heading: 'Better Communication, Greater Transparency',
      description:
          'Stay connected with your landlord through shared records, clear '
          'updates, and a more organized rental experience.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _page4EntranceController = AnimationController(
      vsync: this,
      duration: _page4EntranceDuration,
    );
    _logoEntrance = CurvedAnimation(
      parent: _page4EntranceController,
      curve: const Interval(0.0, 0.56, curve: Curves.easeOutCubic),
    );
    _titleEntrance = CurvedAnimation(
      parent: _page4EntranceController,
      curve: const Interval(0.14, 0.68, curve: Curves.easeOutCubic),
    );
    _taglineEntrance = CurvedAnimation(
      parent: _page4EntranceController,
      curve: const Interval(0.26, 0.78, curve: Curves.easeOutCubic),
    );
    _buttonEntrance = CurvedAnimation(
      parent: _page4EntranceController,
      curve: const Interval(0.38, 1.0, curve: Curves.easeOutCubic),
    );
    _startAutoSlide();
  }

  void _ensureTickerRunning() {
    if (!_ticker.isActive) {
      _lastTickElapsed = Duration.zero;
      _ticker.start();
    }
  }

  void _stopTicker() {
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _lastTickElapsed = Duration.zero;
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTickElapsed == Duration.zero
        ? 1 / 60
        : (elapsed - _lastTickElapsed).inMicroseconds / 1e6;
    _lastTickElapsed = elapsed;

    _fluidEdge.tick(dt);
    _edgeFrameVersion++;

    if (_fluidEdge.isFullyCovered && _incomingPage != null) {
      final landedPage = _incomingPage!;
      _stopTicker();
      setState(() {
        currentPage = landedPage;
        _incomingPage = null;
        _isTransitioning = false;
        _isDragging = false;
      });
      if (currentPage == _pageCount - 1) {
        _autoSlideTimer?.cancel();
        _prewarmAuthAssets();
        _page4EntranceController.forward(from: 0);
      } else {
        _startAutoSlide();
      }
      return;
    }

    if (_fluidEdge.isFullyDismissed) {
      _stopTicker();
      setState(() {
        _incomingPage = null;
        _isTransitioning = false;
        _isDragging = false;
      });
      _startAutoSlide();
      return;
    }

    setState(() {});
  }

  void _startAutoSlide() {
    _autoSlideTimer?.cancel();

    if (currentPage >= _pageCount - 1) {
      return;
    }

    _autoSlideTimer = Timer(_slideDuration, () {
      if (!mounted || _isDragging || _isTransitioning) {
        return;
      }

      if (currentPage < _pageCount - 1) {
        _transitionTo(currentPage + 1, fromRight: true, originY: 0.5);
      }
    });
  }

  void _transitionTo(
    int page, {
    required bool fromRight,
    required double originY,
  }) {
    if (_isTransitioning ||
        _isDragging ||
        _incomingPage != null ||
        page < 0 ||
        page >= _pageCount ||
        page == currentPage) {
      return;
    }

    _autoSlideTimer?.cancel();
    _fluidEdge.startAutoSweep(
      newSide: fromRight ? FluidEdgeSide.right : FluidEdgeSide.left,
      newOriginY: originY,
    );
    setState(() {
      _incomingPage = page;
      _isTransitioning = true;
      _edgeFrameVersion++;
    });
    _ensureTickerRunning();
  }

  void _onHorizontalDragStart(DragStartDetails details, double height) {
    if (_isTransitioning || currentPage == _pageCount - 1) return;
    _autoSlideTimer?.cancel();
    _isDragging = true;
    _dragDistance = 0;
    _dragOriginY = (height <= 0 ? 0.5 : details.localPosition.dy / height)
        .clamp(0.08, 0.92);
  }

  void _onHorizontalDragUpdate(
    DragUpdateDetails details,
    double width,
    double height,
  ) {
    if (!_isDragging || _isTransitioning || currentPage == _pageCount - 1) {
      return;
    }
    if (width <= 0) return;

    _dragDistance += details.delta.dx;
    final touchY = (height <= 0 ? 0.5 : details.localPosition.dy / height)
        .clamp(0.08, 0.92);

    if (_dragDistance < 0 && currentPage < _pageCount - 1) {
      final target = currentPage + 1;
      if (_incomingPage != target || _fluidEdge.side != FluidEdgeSide.right) {
        _fluidEdge.reset(
          newSide: FluidEdgeSide.right,
          newOriginY: _dragOriginY,
        );
        _fluidEdge.isDragging = true;
        setState(() {
          _incomingPage = target;
        });
      }
      _fluidEdge.originY = _fluidEdge.originY * 0.72 + touchY * 0.28;
      _fluidEdge.dragAdvance = (-_dragDistance / width).clamp(0.0, 1.0);
      _fluidEdge.injectDragImpulse(-details.delta.dx / width);
      _ensureTickerRunning();
    } else if (_dragDistance > 0 && currentPage > 0) {
      final target = currentPage - 1;
      if (_incomingPage != target || _fluidEdge.side != FluidEdgeSide.left) {
        _fluidEdge.reset(newSide: FluidEdgeSide.left, newOriginY: _dragOriginY);
        _fluidEdge.isDragging = true;
        setState(() {
          _incomingPage = target;
        });
      }
      _fluidEdge.originY = _fluidEdge.originY * 0.72 + touchY * 0.28;
      _fluidEdge.dragAdvance = (_dragDistance / width).clamp(0.0, 1.0);
      _fluidEdge.injectDragImpulse(details.delta.dx / width);
      _ensureTickerRunning();
    } else if (_incomingPage != null) {
      _fluidEdge.dragAdvance = 0.0;
    }
  }

  void _onHorizontalDragEnd(DragEndDetails details, double width) {
    if (!_isDragging || _isTransitioning) return;
    _isDragging = false;

    if (_incomingPage == null) {
      _stopTicker();
      _startAutoSlide();
      return;
    }

    final velocityPx = details.primaryVelocity ?? 0;
    final goingRightToLeft = _fluidEdge.side == FluidEdgeSide.right;
    final flickVelocityNormalized = width > 0
        ? (goingRightToLeft ? -velocityPx / width : velocityPx / width)
        : 0.0;
    final shouldComplete =
        _fluidEdge.dragAdvance >= 0.24 || flickVelocityNormalized > 0.7;

    setState(() {
      _isTransitioning = true;
    });
    _fluidEdge.releaseDrag(
      shouldComplete: shouldComplete,
      normalizedFlickVelocity: flickVelocityNormalized,
    );
    _ensureTickerRunning();
  }

  void _onHorizontalDragCancel() {
    if (!_isDragging || _isTransitioning) return;
    _isDragging = false;

    if (_incomingPage == null) {
      _stopTicker();
      _startAutoSlide();
      return;
    }

    setState(() {
      _isTransitioning = true;
    });
    _fluidEdge.releaseDrag(shouldComplete: false);
    _ensureTickerRunning();
  }

  void _prewarmAuthAssets() {
    if (!mounted) return;
    precacheImage(const AssetImage('assets/images/google_logo.png'), context);
    precacheImage(const AssetImage('assets/images/app_icon.png'), context);
  }

  void _openAuthScreen() {
    Navigator.push(context, _OnboardingToAuthRoute());
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _ticker.dispose();
    _page4EntranceController.dispose();
    super.dispose();
  }

  Widget _buildPageContent(int pageIndex, {required bool isIncoming}) {
    if (pageIndex < _featurePageCount) {
      return _featurePages[pageIndex];
    }
    if (isIncoming) {
      return const SizedBox.shrink();
    }
    return _WelcomePage(
      logoEntrance: _logoEntrance,
      titleEntrance: _titleEntrance,
      taglineEntrance: _taglineEntrance,
    );
  }

  Widget _buildPageLayer(int pageIndex, {required bool isIncoming}) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Transform.scale(
            scaleX: _pageBackgroundScales[pageIndex].dx,
            scaleY: _pageBackgroundScales[pageIndex].dy,
            child: Image.asset(
              'assets/images/onboarding_background.jpg',
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
        ),
        SafeArea(
          child: Column(
            children: [
              Expanded(
                child: _buildPageContent(pageIndex, isIncoming: isIncoming),
              ),
              const SizedBox(height: _footerReservedHeight),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool swipeDisabled = currentPage == _pageCount - 1;
    final incoming = _incomingPage;
    final activeDotIndex =
        incoming != null &&
            incoming < _featurePageCount &&
            _fluidEdge.averageAdvance >= 0.5
        ? incoming
        : math.min(currentPage, _featurePageCount - 1);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F5F0),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = constraints.maxWidth;
          final screenHeight = constraints.maxHeight;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: swipeDisabled
                ? null
                : (details) => _onHorizontalDragStart(details, screenHeight),
            onHorizontalDragUpdate: swipeDisabled
                ? null
                : (details) => _onHorizontalDragUpdate(
                    details,
                    screenWidth,
                    screenHeight,
                  ),
            onHorizontalDragEnd: swipeDisabled
                ? null
                : (details) => _onHorizontalDragEnd(details, screenWidth),
            onHorizontalDragCancel: swipeDisabled
                ? null
                : _onHorizontalDragCancel,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildPageLayer(currentPage, isIncoming: false),
                if (incoming != null)
                  ClipPath(
                    clipper: FluidEdgeClipper(
                      _fluidEdge,
                      repaintVersion: _edgeFrameVersion,
                    ),
                    child: _buildPageLayer(incoming, isIncoming: true),
                  ),
                SafeArea(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(32, 12, 32, 40),
                      child: SizedBox(
                        height: 64,
                        child: currentPage < _featurePageCount
                            ? Center(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: List.generate(
                                    _featurePageCount,
                                    (index) => Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: activeDotIndex == index
                                            ? const Color(0xFF163B26)
                                            : Colors.white.withValues(
                                                alpha: 0.45,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : AnimatedBuilder(
                                animation: _buttonEntrance,
                                builder: (context, child) {
                                  final t = _buttonEntrance.value.clamp(
                                    0.0,
                                    1.0,
                                  );
                                  return Opacity(
                                    opacity: t,
                                    child: Transform.translate(
                                      offset: Offset(0, 24 * (1 - t)),
                                      child: IgnorePointer(
                                        ignoring: t < 0.5,
                                        child: child,
                                      ),
                                    ),
                                  );
                                },
                                child: _GetStartedButton(
                                  onPressed: _openAuthScreen,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FeaturePage extends StatelessWidget {
  const _FeaturePage({
    required this.imageAsset,
    required this.heading,
    required this.description,
  });

  final String imageAsset;
  final String heading;
  final String description;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 560;
        final verticalPadding = compact ? 12.0 : 20.0;
        final imageSize = math
            .min(
              320.0,
              math.min(
                constraints.maxWidth - 56,
                constraints.maxHeight * (compact ? 0.38 : 0.46),
              ),
            )
            .clamp(0.0, 320.0);

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: 28,
            vertical: verticalPadding,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - verticalPadding * 2).clamp(
                0.0,
                double.infinity,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  imageAsset,
                  width: imageSize,
                  height: imageSize,
                  fit: BoxFit.contain,
                ),
                SizedBox(height: compact ? 12 : 20),
                Text(
                  heading,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w800,
                    fontSize: compact ? 24 : 28,
                    height: 1.2,
                    letterSpacing: -0.4,
                    color: const Color(0xFF163B26),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w500,
                    fontSize: compact ? 14.5 : 15.5,
                    height: 1.55,
                    color: const Color(0xFF4E5D53),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({
    required this.logoEntrance,
    required this.titleEntrance,
    required this.taglineEntrance,
  });

  final Animation<double> logoEntrance;
  final Animation<double> titleEntrance;
  final Animation<double> taglineEntrance;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxHeight < 460 || constraints.maxWidth < 340;
        final logoSize = compact ? 104.0 : 120.0;
        final titleSize = compact ? 28.0 : 34.0;
        final taglineSize = compact ? 15.0 : 16.5;

        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TenantTrailBranding(
                  logoSize: logoSize,
                  titleFontSize: titleSize,
                  taglineFontSize: taglineSize,
                  logoSpacing: compact ? 18 : 24,
                  taglineSpacing: compact ? 8 : 10,
                  enableHero: true,
                  logoEntrance: logoEntrance,
                  titleEntrance: titleEntrance,
                  taglineEntrance: taglineEntrance,
                ),
                const ExcludeSemantics(
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 1,
                      height: 1,
                      child: Opacity(
                        opacity: 0.004,
                        child: Text(
                          'Aa',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GetStartedButton extends StatefulWidget {
  const _GetStartedButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_GetStartedButton> createState() => _GetStartedButtonState();
}

class _GetStartedButtonState extends State<_GetStartedButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        setState(() {
          _isPressed = true;
        });
      },
      onTapUp: (_) {
        setState(() {
          _isPressed = false;
        });
      },
      onTapCancel: () {
        setState(() {
          _isPressed = false;
        });
      },
      onTap: widget.onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        width: double.infinity,
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _isPressed ? const Color(0xFF1F5634) : const Color(0xFF163B26),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF163B26).withValues(alpha: 0.22),
              offset: const Offset(0, 8),
              blurRadius: 20,
            ),
          ],
        ),
        child: const Text(
          'Get Started',
          style: TextStyle(
            fontFamily: 'Manrope',
            fontWeight: FontWeight.w700,
            fontSize: 16.5,
            height: 1.4,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _OnboardingToAuthRoute extends PageRoute<void> {
  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 1800);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 750);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return const AuthScreen();
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeInOutCubic)),
      child: child,
    );
  }
}

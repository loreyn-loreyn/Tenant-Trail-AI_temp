import 'dart:ui';

import 'package:material_ui/material_ui.dart';

class TenantTrailBranding extends StatelessWidget {
  static const String logoHeroTag = 'tenant_trail_hero_logo';
  static const String titleHeroTag = 'tenant_trail_hero_title';
  static const String taglineHeroTag = 'tenant_trail_hero_tagline';

  final double logoSize;
  final double? titleFontSize;
  final double? taglineFontSize;
  final double? logoSpacing;
  final double? taglineSpacing;
  final bool showTitle;
  final bool showTagline;
  final bool horizontal;
  final bool enableHero;
  final bool lightOnDark;
  final Animation<double>? logoEntrance;
  final Animation<double>? titleEntrance;
  final Animation<double>? taglineEntrance;

  const TenantTrailBranding({
    super.key,
    this.logoSize = 128,
    this.titleFontSize,
    this.taglineFontSize,
    this.logoSpacing,
    this.taglineSpacing,
    this.showTitle = true,
    this.showTagline = true,
    this.horizontal = false,
    this.enableHero = false,
    this.lightOnDark = false,
    this.logoEntrance,
    this.titleEntrance,
    this.taglineEntrance,
  });

  static RectTween _linearRectTween(Rect? begin, Rect? end) {
    return RectTween(begin: begin, end: end);
  }

  Widget _buildLogoBox(double size) {
    final radius = horizontal ? 14.0 : size * (26.0 / 128.0);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * (16 / 128)),
      decoration: BoxDecoration(
        color: lightOnDark
            ? Colors.white.withValues(alpha: 0.96)
            : const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: lightOnDark
              ? Colors.white.withValues(alpha: 0.25)
              : const Color(0xFFE2DFD5),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF163B26).withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Image.asset('assets/images/app_icon.png', fit: BoxFit.contain),
    );
  }

  Widget _wrapEntrance(
    Widget child,
    Animation<double>? animation, {
    double offsetY = 28,
  }) {
    if (animation == null) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, builtChild) {
        final t = animation.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, offsetY * (1 - t)),
            child: builtChild,
          ),
        );
      },
    );
  }

  Widget _wrapLogoHero(Widget child) {
    if (!enableHero) return child;
    return Hero(
      tag: logoHeroTag,
      createRectTween: _linearRectTween,
      flightShuttleBuilder:
          (
            flightContext,
            animation,
            flightDirection,
            fromHeroContext,
            toHeroContext,
          ) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final size = constraints.biggest.shortestSide;
                if (size <= 0 || !size.isFinite) {
                  return toHeroContext.widget;
                }
                return Center(child: _buildLogoBox(size));
              },
            );
          },
      child: child,
    );
  }

  Widget _wrapTextHero({
    required String tag,
    required TextStyle style,
    required String text,
    required TextAlign textAlign,
    required Widget child,
  }) {
    if (!enableHero) return child;
    return Hero(
      tag: tag,
      createRectTween: _linearRectTween,
      flightShuttleBuilder:
          (
            flightContext,
            animation,
            flightDirection,
            fromHeroContext,
            toHeroContext,
          ) {
            final fromHero = fromHeroContext.widget as Hero;
            final toHero = toHeroContext.widget as Hero;
            final fromText = _extractTextStyle(fromHero.child) ?? style;
            final toText = _extractTextStyle(toHero.child) ?? style;

            return Material(
              type: MaterialType.transparency,
              child: AnimatedBuilder(
                animation: animation,
                builder: (context, _) {
                  final lerpedStyle =
                      TextStyle.lerp(
                        fromText,
                        toText,
                        Curves.easeInOutCubic.transform(animation.value),
                      ) ??
                      toText;
                  return FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: horizontal
                        ? Alignment.centerLeft
                        : Alignment.center,
                    child: Text(
                      text,
                      textAlign: textAlign,
                      maxLines: 1,
                      softWrap: false,
                      style: lerpedStyle,
                    ),
                  );
                },
              ),
            );
          },
      child: Material(type: MaterialType.transparency, child: child),
    );
  }

  static TextStyle? _extractTextStyle(Widget widget) {
    if (widget is Text) return widget.style;
    if (widget is Material && widget.child is Text) {
      return (widget.child! as Text).style;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveTitleSize = titleFontSize ?? (horizontal ? 18.0 : 32.0);
    final effectiveTaglineSize = taglineFontSize ?? 13.0;
    final effectiveLogoSpacing = logoSpacing ?? 12.0;
    final effectiveTaglineSpacing = taglineSpacing ?? (horizontal ? 4.0 : 8.0);

    final titleStyle = TextStyle(
      fontFamily: 'Manrope',
      fontWeight: FontWeight.w800,
      fontSize: effectiveTitleSize,
      height: 1.2,
      letterSpacing: -0.4,
      color: lightOnDark ? Colors.white : const Color(0xFF163B26),
    );

    final taglineStyle = TextStyle(
      fontFamily: 'Manrope',
      fontWeight: FontWeight.w500,
      fontSize: effectiveTaglineSize,
      height: lerpDouble(1.5, 1.625, 1.0),
      color: lightOnDark
          ? Colors.white.withValues(alpha: 0.78)
          : const Color(0xFF4E5D53),
    );

    final logoWidget = _wrapEntrance(
      _wrapLogoHero(_buildLogoBox(logoSize)),
      logoEntrance,
      offsetY: 32,
    );

    final titleWidget = showTitle
        ? _wrapEntrance(
            _wrapTextHero(
              tag: titleHeroTag,
              style: titleStyle,
              text: 'Tenant Trail',
              textAlign: horizontal ? TextAlign.start : TextAlign.center,
              child: Text(
                'Tenant Trail',
                textAlign: horizontal ? TextAlign.start : TextAlign.center,
                style: titleStyle,
              ),
            ),
            titleEntrance,
            offsetY: 26,
          )
        : null;

    final taglineWidget = showTagline
        ? _wrapEntrance(
            _wrapTextHero(
              tag: taglineHeroTag,
              style: taglineStyle,
              text: 'A shared record. A fair outcome.',
              textAlign: horizontal ? TextAlign.start : TextAlign.center,
              child: Text(
                'A shared record. A fair outcome.',
                textAlign: horizontal ? TextAlign.start : TextAlign.center,
                style: taglineStyle,
              ),
            ),
            taglineEntrance,
            offsetY: 22,
          )
        : null;

    final brandingText = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: horizontal
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        ?titleWidget,
        if (taglineWidget != null) ...[
          SizedBox(height: effectiveTaglineSpacing),
          taglineWidget,
        ],
      ],
    );

    if (horizontal) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          logoWidget,
          if (showTitle || showTagline) ...[
            const SizedBox(width: 12),
            brandingText,
          ],
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        logoWidget,
        if (showTitle || showTagline) ...[
          SizedBox(height: effectiveLogoSpacing),
          brandingText,
        ],
      ],
    );
  }
}

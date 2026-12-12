import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tenant_trail/core/widgets/tenant_trail_branding.dart';
import 'package:tenant_trail/features/onboarding/welcome_screen.dart';
import 'package:tenant_trail/features/splash/animated_splash_screen.dart';
import 'package:tenant_trail/main.dart';

Finder _paginationIndicators() {
  return find.byWidgetPredicate((widget) {
    if (widget is! Container) return false;
    final decoration = widget.decoration;
    return decoration is BoxDecoration && decoration.shape == BoxShape.circle;
  });
}

Finder _assetImage(String assetPath) {
  return find.byWidgetPredicate(
    (widget) =>
        widget is Image &&
        widget.image is AssetImage &&
        (widget.image as AssetImage).assetName == assetPath,
  );
}

Future<void> _swipeToNextPage(WidgetTester tester) async {
  final gesture = await tester.startGesture(const Offset(300, 300));
  await gesture.moveBy(const Offset(-300, 0));
  await tester.pump(const Duration(milliseconds: 80));
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('four onboarding pages have three feature indicators', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: TenantTrailApp()));

    expect(find.text('Your Home, All in One Place'), findsOneWidget);
    expect(_assetImage('assets/images/PAGE 1 ICON.png'), findsOneWidget);
    expect(
      find.text(
        'Keep your rental information organized and easily accessible. Find your residence details whenever you need them.',
      ),
      findsOneWidget,
    );
    expect(find.text('Next'), findsNothing);
    expect(find.text('Get Started'), findsNothing);
    expect(_paginationIndicators(), findsNWidgets(3));

    final gesture = await tester.startGesture(const Offset(300, 300));
    await gesture.moveBy(const Offset(-300, 0));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Your Home, All in One Place'), findsOneWidget);
    expect(find.text('Report Issues, Track Progress'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Your Home, All in One Place'), findsNothing);
    expect(find.text('Report Issues, Track Progress'), findsOneWidget);
    expect(_assetImage('assets/images/PAGE 2 ICON.png'), findsOneWidget);
    expect(_paginationIndicators(), findsNWidgets(3));

    await _swipeToNextPage(tester);
    expect(
      find.text('Better Communication, Greater Transparency'),
      findsOneWidget,
    );
    expect(_assetImage('assets/images/PAGE 3 ICON.png'), findsOneWidget);
    expect(_paginationIndicators(), findsNWidgets(3));

    await _swipeToNextPage(tester);

    expect(find.byType(TenantTrailBranding), findsOneWidget);
    expect(_assetImage('assets/images/PAGE 3 ICON.png'), findsNothing);
    expect(find.text('Get Started'), findsOneWidget);
    expect(_paginationIndicators(), findsNothing);
  });

  testWidgets('onboarding advances automatically and fits a narrow phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: WelcomeScreen())),
    );
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(find.text('Report Issues, Track Progress'), findsOneWidget);
    expect(_paginationIndicators(), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Page 4 starts empty during swipe, animates in, and transitions to AuthScreen',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: TenantTrailApp()));

      await _swipeToNextPage(tester);
      await _swipeToNextPage(tester);

      final gesture = await tester.startGesture(const Offset(320, 300));
      await gesture.moveBy(const Offset(-220, 0));
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.byType(TenantTrailBranding), findsNothing);
      expect(find.text('Get Started'), findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.byType(TenantTrailBranding), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);

      await tester.tap(find.text('Get Started'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();

      expect(find.text('Continue'), findsOneWidget);
      expect(find.byType(TenantTrailBranding), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('animated splash zooms in and dismisses cleanly', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: TenantTrailApp(showSplash: true)),
    );

    expect(find.byType(AnimatedSplashScreen), findsOneWidget);
    expect(_assetImage('assets/images/app_icon.png'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.byType(AnimatedSplashScreen), findsNothing);
    expect(find.text('Your Home, All in One Place'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

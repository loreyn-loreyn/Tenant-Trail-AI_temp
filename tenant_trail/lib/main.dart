import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'backend/config/app_config.dart';
import 'backend/data/supabase/supabase_client.dart';
import 'backend/providers.dart';
import 'features/auth/choose_role_screen.dart';
import 'features/auth/reset_password_screen.dart';
import 'features/auth/tenant_signup_screen.dart';
import 'features/onboarding/welcome_screen.dart';
import 'features/shell/landlord_shell.dart';
import 'features/shell/tenant_shell.dart';
import 'features/splash/animated_splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();
  if (config.isCloud) {
    await initializeSupabaseClient(config);
  }
  runApp(const ProviderScope(child: TenantTrailApp(showSplash: true)));
}

class TenantTrailApp extends StatelessWidget {
  const TenantTrailApp({super.key, this.showSplash = false});

  final bool showSplash;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Tenant Trail',
      theme: ThemeData(
        fontFamily: 'Manrope',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF236138)),
      ),
      home: showSplash ? const _SplashHost() : const AuthGate(),
    );
  }
}

class _SplashHost extends StatefulWidget {
  const _SplashHost();

  @override
  State<_SplashHost> createState() => _SplashHostState();
}

class _SplashHostState extends State<_SplashHost> {
  bool _splashComplete = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const AuthGate(),
        if (!_splashComplete)
          AnimatedSplashScreen(
            onComplete: () {
              if (mounted) {
                setState(() => _splashComplete = true);
              }
            },
          ),
      ],
    );
  }
}

class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  String? _resolvedForUserId;
  Future<AuthDestination>? _destinationFuture;

  void _ensureDestinationFuture(String userId) {
    if (_resolvedForUserId == userId && _destinationFuture != null) {
      return;
    }
    _resolvedForUserId = userId;
    final authRepo = ref.read(authRepositoryProvider);
    _destinationFuture = resolveAuthDestination(authRepo);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<bool>>(passwordRecoveryProvider, (previous, next) {
      final wasPending = previous?.asData?.value ?? false;
      final isPending = next.asData?.value ?? false;
      if (!wasPending && isPending && mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const ResetPasswordScreen()),
          (route) => false,
        );
      }
    });

    final authRepo = ref.watch(authRepositoryProvider);
    final isRecoveryPending =
        ref.watch(passwordRecoveryProvider).asData?.value ??
        authRepo.isPasswordRecoveryPending;
    if (isRecoveryPending) {
      return const ResetPasswordScreen();
    }

    final authState = ref.watch(authStateProvider);
    final userId = authState.asData?.value ?? authRepo.currentUserId;

    if (userId == null) {
      _resolvedForUserId = null;
      _destinationFuture = null;
      return const WelcomeScreen();
    }

    _ensureDestinationFuture(userId);

    return FutureBuilder<AuthDestination>(
      future: _destinationFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _StartupLoadingScreen();
        }
        if (snapshot.hasError) {
          return const WelcomeScreen();
        }

        final destination = snapshot.data ?? AuthDestination.welcome;
        return switch (destination) {
          AuthDestination.welcome => const WelcomeScreen(),
          AuthDestination.chooseRole => const ChooseRoleScreen(),
          AuthDestination.landlordHome => const LandlordShell(),
          AuthDestination.tenantHome => const TenantShell(),
          AuthDestination.tenantJoinUnit => const TenantSignupScreen(),
        };
      },
    );
  }
}

class _StartupLoadingScreen extends StatelessWidget {
  const _StartupLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFFF6F5F0),
      body: Center(child: CircularProgressIndicator(color: Color(0xFF163B26))),
    );
  }
}

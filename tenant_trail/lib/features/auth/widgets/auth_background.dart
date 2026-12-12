import 'package:material_ui/material_ui.dart';

class AuthBackground extends StatelessWidget {
  const AuthBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/onboarding_background.jpg',
            fit: BoxFit.cover,
          ),
        ),
        child,
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

class AuthProgressTrail extends StatelessWidget {
  final int currentStep;

  const AuthProgressTrail({super.key, required this.currentStep})
      : assert(currentStep >= 1 && currentStep <= 3);

  static const Color _forestDark = Color(0xFF163B26);
  static const Color _forestMid = Color(0xFF1F5634);
  static const Color _track = Color(0xFFD2CEC2);
  static const Color _secondary = Color(0xFF4E5D53);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var step = 1; step <= 3; step++) ...[
              if (step > 1) const SizedBox(width: 10),
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                width: step == currentStep ? 52 : 32,
                height: 9,
                decoration: BoxDecoration(
                  color: step == currentStep
                      ? _forestDark
                      : step < currentStep
                          ? _forestMid
                          : _track,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Step $currentStep of 3',
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: _secondary,
          ),
        ),
      ],
    );
  }
}

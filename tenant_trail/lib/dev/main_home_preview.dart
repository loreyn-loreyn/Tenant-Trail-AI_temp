import 'package:material_ui/material_ui.dart';

import '../features/home/tenant/tenant_home_screen.dart';

void main() {
  runApp(const HomePreview());
}

class HomePreview extends StatelessWidget {
  const HomePreview({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Tenant Trail',
      theme: ThemeData(
        fontFamily: 'Manrope',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF236138)),
      ),
      home: const TenantHomeScreen(),
    );
  }
}

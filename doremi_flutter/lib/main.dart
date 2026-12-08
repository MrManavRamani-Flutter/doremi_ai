import 'package:flutter/material.dart';
import 'screens/omni_os_shell.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OmniOsApp());
}

class OmniOsApp extends StatelessWidget {
  const OmniOsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RoyalPixel 36',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme(),
      home: const OmniOsShell(),
    );
  }
}

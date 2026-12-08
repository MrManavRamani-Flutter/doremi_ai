import 'package:flutter/material.dart';
import 'screens/mobile_assistant_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DoremiOsApp());
}

class DoremiOsApp extends StatelessWidget {
  const DoremiOsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Doremi OS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme(),
      home: const MobileAssistantScreen(),
    );
  }
}

import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'screens/deskboard_screen.dart';
import 'screens/desktop_pet_screen.dart';
import 'screens/mobile_assistant_screen.dart';
import 'services/native_bridge.dart';
import 'services/backend_service.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
    NativeBridge.initialize();
    BackendService().connect();
  }
  runApp(const DoremiApp());
}

class DoremiApp extends StatelessWidget {
  const DoremiApp({super.key});

  @override
  Widget build(BuildContext context) {
    final isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
    return MaterialApp(
      title: 'Doremi AI OS',
      debugShowCheckedModeBanner: false,
      theme: isMobile
          ? AppTheme.darkTheme()
          : ThemeData(
              brightness: Brightness.dark,
              scaffoldBackgroundColor: Colors.transparent,
              colorScheme: const ColorScheme.dark(
                primary: AppColors.primary,
                secondary: AppColors.secondary,
                surface: AppColors.surface,
              ),
              fontFamily: '.SF Pro Text',
              useMaterial3: true,
            ),
      home: isMobile
          ? const MobileAssistantScreen()
          : ValueListenableBuilder<String>(
              valueListenable: NativeBridge.windowModeNotifier,
              builder: (context, mode, _) {
                if (mode == 'pet') {
                  return const DesktopPetScreen();
                }
                return const DeskboardScreen();
              },
            ),
    );
  }
}

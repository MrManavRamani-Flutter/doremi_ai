import 'package:flutter/material.dart';
import 'screens/splash_screen.dart';
import 'services/issue_logger.dart';
import 'theme/app_theme.dart';
import 'theme/theme_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await IssueLogger().initialize();
  runApp(const OmniOsApp());
}

class OmniOsApp extends StatefulWidget {
  const OmniOsApp({super.key});

  @override
  State<OmniOsApp> createState() => _OmniOsAppState();
}

class _OmniOsAppState extends State<OmniOsApp> {
  final ThemeManager _themeMgr = ThemeManager();

  @override
  void initState() {
    super.initState();
    _themeMgr.initialize();
    _themeMgr.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    _themeMgr.removeListener(_onThemeChanged);
    super.dispose();
  }

  void _onThemeChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: _themeMgr.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(
        _themeMgr.current,
        fontFamily: _themeMgr.fontFamily,
        cardRadius: _themeMgr.cardRadius,
      ),
      themeAnimationDuration: const Duration(milliseconds: 350),
      themeAnimationCurve: Curves.easeInOut,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(_themeMgr.fontScale),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const FuturisticSplashScreen(),
    );
  }
}

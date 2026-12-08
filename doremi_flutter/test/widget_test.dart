import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:doremi_flutter/theme/app_theme.dart';
import 'package:doremi_flutter/theme/theme_manager.dart';
import 'package:doremi_flutter/widgets/media_view_modes.dart';
import 'package:doremi_flutter/screens/tools/theme_studio_screen.dart';
import 'package:doremi_flutter/screens/tools/folder_explorer_screen.dart';

void main() {
  test('ThemeManager has 20 presets and 7 MediaViewMode layouts', () {
    final mgr = ThemeManager();
    expect(ThemeManager.presets.length, 20);
    expect(ThemeManager.widgetStyles.length, 5);
    expect(MediaViewMode.values.length, 7);
    expect(mgr.cardRadius, 14.0);
    final theme = AppTheme.buildTheme(
      ThemeManager.presets.first,
      fontFamily: mgr.fontFamily,
      cardRadius: 24.0,
    );
    expect(theme.useMaterial3, isTrue);
  });

  testWidgets('ThemeStudioScreen renders widget and layout customizer',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(ThemeManager.presets.first),
        home: const ThemeStudioScreen(),
      ),
    );
    expect(find.text('Brand, Icon & Theme Studio'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('All Widgets UI & Home Widget Customizer'),
      250.0,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('All Widgets UI & Home Widget Customizer'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('20 Curated Themes'),
      250.0,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('20 Curated Themes'), findsOneWidget);
  });

  testWidgets('FolderExplorerScreen renders date asc/desc and format controls',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(ThemeManager.presets.first),
        home: const FolderExplorerScreen(folderPath: '/tmp'),
      ),
    );
    await tester.pump();
    expect(find.text('Direct File & Folder Explorer'), findsOneWidget);
    expect(find.text('Newest ↓'), findsOneWidget);
    expect(find.text('Oldest ↑'), findsOneWidget);
  });
}
